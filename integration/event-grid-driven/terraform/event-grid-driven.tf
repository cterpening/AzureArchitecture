# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_eventgrid_topic" "orders" {
  name                = "evgt-orders-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventgrid_domain" "main" {
  name                = "evgd-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventgrid_domain_topic" "inventory" {
  name                = "inventory"
  domain_name         = azurerm_eventgrid_domain.main.name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_queue" "inventory_updates" {
  name         = "inventory-updates"
  namespace_id = azurerm_servicebus_namespace.main.id
}

resource "azurerm_eventgrid_event_subscription" "domain_to_sb" {
  name  = "evgs-inventory-sb"
  scope = azurerm_eventgrid_domain.main.id

  service_bus_queue_id = azurerm_servicebus_queue.inventory_updates.id

  included_event_types = ["inventory.updated", "inventory.low"]

  retry_policy {
    max_delivery_attempts = 30
    event_time_to_live    = 1440
  }
}

resource "azurerm_role_assignment" "evg_sb_sender" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = azurerm_eventgrid_domain.main.identity[0].principal_id
}

resource "azurerm_storage_account" "func" {
  name                            = "stfunc${var.project_name}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = true
  tags                            = local.common_tags
}

resource "azurerm_service_plan" "func" {
  name                = "asp-func-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = "Y1"
  tags                = local.common_tags
}

resource "azurerm_linux_function_app" "dlq" {
  name                       = "func-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  service_plan_id            = azurerm_service_plan.func.id
  storage_account_name       = azurerm_storage_account.func.name
  storage_account_access_key = azurerm_storage_account.func.primary_access_key
  tags                       = local.common_tags

  site_config {
    application_stack {
      node_version = "22"
    }
  }

  app_settings = {
    FUNCTIONS_WORKER_RUNTIME     = "node"
    SERVICEBUS_CONNECTION_STRING = azurerm_servicebus_namespace.main.default_primary_connection_string
  }

  identity {
    type = "SystemAssigned"
  }
}
