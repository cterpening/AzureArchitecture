###############################################################################
# VNet + Subnet for VNet integration
###############################################################################
resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = [var.vnet_address_space]
  tags                = local.tags
}

resource "azurerm_subnet" "logic_app" {
  name                 = local.subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.logic_app_subnet_prefix]

  delegation {
    name = "logic-app-delegation"
    service_delegation {
      name    = "Microsoft.Web/serverFarms"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}

###############################################################################
# Storage Account (Logic Apps Standard requires storage)
###############################################################################
resource "azurerm_storage_account" "main" {
  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

###############################################################################
# Log Analytics Workspace + App Insights
###############################################################################

resource "azurerm_application_insights" "main" {
  name                = local.app_insights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = one(azurerm_log_analytics_workspace.main[*].id)
  application_type    = "web"
  tags                = local.tags
}

###############################################################################
# App Service Plan (WS1 = Logic Apps Standard)
###############################################################################
resource "azurerm_service_plan" "main" {
  name                = local.plan_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Windows"
  sku_name            = "WS1"
  tags                = local.tags
}

###############################################################################
# Logic App Standard
###############################################################################
module "workflow_main" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                                     = local.logic_app_name
  location                                 = azurerm_resource_group.main.location
  tags                                     = local.tags
  parent_id                                = azurerm_resource_group.main.id
  managed_identities                       = { system_assigned = true }
  kind                                     = "logicapp"
  os_type                                  = "Windows"
  service_plan_resource_id                 = azurerm_service_plan.main.id
  public_network_access_enabled            = true
  https_only                               = true
  ftp_publish_basic_authentication_enabled = true
  scm_publish_basic_authentication_enabled = true
  client_affinity_enabled                  = false
  app_settings                             = local.workflow_main_app_settings
  virtual_network_subnet_id                = azurerm_subnet.logic_app.id
  storage_account_name                     = azurerm_storage_account.main.name
  storage_account_access_key               = azurerm_storage_account.main.primary_access_key
  enable_telemetry                         = false
}

locals {
  workflow_main_app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"              = "dotnet"
    "WEBSITE_NODE_DEFAULT_VERSION"          = "~18"
    "APPINSIGHTS_INSTRUMENTATIONKEY"        = azurerm_application_insights.main.instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.main.connection_string
  }
}
