# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "environment_env" {
  source  = "Azure/avm-res-app-managedenvironment/azurerm"
  version = "0.2.1"

  name                                       = "cae-${local.prefix}"
  location                                   = local.location
  resource_group_name                        = azurerm_resource_group.rg.name
  tags                                       = local.tags
  log_analytics_workspace_destination        = var.enable_monitoring ? "log-analytics" : "none"
  log_analytics_workspace_customer_id        = one(azurerm_log_analytics_workspace.law[*].workspace_id)
  log_analytics_workspace_primary_shared_key = one(azurerm_log_analytics_workspace.law[*].primary_shared_key)
  enable_telemetry                           = var.enable_avm_telemetry
}

resource "azurerm_servicebus_namespace" "sb" {
  name                = "sb-${local.prefix}"
  location            = local.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_servicebus_topic" "orders" {
  name         = "orders"
  namespace_id = azurerm_servicebus_namespace.sb.id
}

resource "azurerm_servicebus_subscription" "processor" {
  name               = "processor-sub"
  topic_id           = azurerm_servicebus_topic.orders.id
  max_delivery_count = 3
}

resource "azurerm_container_registry" "acr" {
  name                = "acr${replace(local.prefix, "-", "")}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = local.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.tags
}

resource "azurerm_role_assignment" "acr_pull" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.aca_identity.principal_id
}

resource "azurerm_role_assignment" "sb_data_owner" {
  scope                = azurerm_servicebus_namespace.sb.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_user_assigned_identity.aca_identity.principal_id
}

resource "azurerm_container_app_environment_dapr_component" "pubsub" {
  name                         = "pubsub"
  container_app_environment_id = module.environment_env.resource_id
  component_type               = "pubsub.azure.servicebus.topics"
  version                      = "v1"
  ignore_errors                = false

  metadata {
    name  = "namespaceName"
    value = "${azurerm_servicebus_namespace.sb.name}.servicebus.windows.net"
  }

  metadata {
    name  = "azureClientId"
    value = azurerm_user_assigned_identity.aca_identity.client_id
  }
}

resource "azurerm_container_app" "order_processor" {
  name                         = "ca-order-processor"
  container_app_environment_id = module.environment_env.resource_id
  resource_group_name          = azurerm_resource_group.rg.name
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aca_identity.id]
  }

  dapr {
    app_id       = "order-processor"
    app_port     = 5001
    app_protocol = "http"
  }

  template {
    container {
      name   = "order-processor"
      image  = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
      cpu    = 0.25
      memory = "0.5Gi"
    }
    min_replicas = 1
    max_replicas = 5
  }

  tags = local.tags
}

resource "azurerm_container_app" "order_publisher" {
  name                         = "ca-order-publisher"
  container_app_environment_id = module.environment_env.resource_id
  resource_group_name          = azurerm_resource_group.rg.name
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aca_identity.id]
  }

  dapr {
    app_id       = "order-publisher"
    app_port     = 5002
    app_protocol = "http"
  }

  template {
    container {
      name   = "order-publisher"
      image  = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
      cpu    = 0.25
      memory = "0.5Gi"
    }
    min_replicas = 1
    max_replicas = 3
  }

  tags = local.tags
}
