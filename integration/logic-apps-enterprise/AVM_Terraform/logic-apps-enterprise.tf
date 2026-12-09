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

resource "azurerm_servicebus_topic" "orders" {
  name         = "orders"
  namespace_id = azurerm_servicebus_namespace.main.id
}

resource "azurerm_servicebus_topic" "notifications" {
  name         = "notifications"
  namespace_id = azurerm_servicebus_namespace.main.id
}

resource "azurerm_servicebus_subscription" "orders_fulfillment" {
  name               = "fulfillment"
  topic_id           = azurerm_servicebus_topic.orders.id
  max_delivery_count = 10
}

resource "azurerm_storage_account" "logic_apps" {
  name                     = "stlogic${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_service_plan" "logic_apps" {
  name                = "asp-logic-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Windows"
  sku_name            = "WS1"
  tags                = local.common_tags
}

module "workflow_main" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                                     = "logic-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                                 = azurerm_resource_group.main.location
  tags                                     = local.common_tags
  parent_id                                = azurerm_resource_group.main.id
  managed_identities                       = { system_assigned = true }
  kind                                     = "logicapp"
  os_type                                  = "Windows"
  service_plan_resource_id                 = azurerm_service_plan.logic_apps.id
  public_network_access_enabled            = true
  https_only                               = false
  ftp_publish_basic_authentication_enabled = true
  scm_publish_basic_authentication_enabled = true
  client_affinity_enabled                  = false
  app_settings                             = local.workflow_main_app_settings
  storage_account_name                     = azurerm_storage_account.logic_apps.name
  storage_account_access_key               = azurerm_storage_account.logic_apps.primary_access_key
  enable_telemetry                         = false
}

locals {
  workflow_main_app_settings = {
    FUNCTIONS_WORKER_RUNTIME       = "dotnet"
    WEBSITE_NODE_DEFAULT_VERSION   = "~18"
    SERVICEBUS_CONNECTION_STRING   = azurerm_servicebus_namespace.main.default_primary_connection_string
    APPINSIGHTS_INSTRUMENTATIONKEY = one(azurerm_application_insights.main[*].instrumentation_key)
  }
}

resource "azurerm_logic_app_integration_account" "main" {
  name                = "ia-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "Basic"
  tags                = local.common_tags
}

resource "azurerm_role_assignment" "logic_sb_sender" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = module.workflow_main.resource.identity[0].principal_id
}

resource "azurerm_role_assignment" "logic_sb_receiver" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = module.workflow_main.resource.identity[0].principal_id
}
