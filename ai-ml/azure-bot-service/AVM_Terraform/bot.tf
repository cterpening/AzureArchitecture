###############################################################################
# Log Analytics + App Insights for bot telemetry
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
# Azure Bot Service (Bot Channels Registration)
# Note: Azure Bot Service requires a pre-created Microsoft App ID (AAD app registration)
###############################################################################
module "bot_main" {
  source  = "Azure/avm-res-botservice-botservice/azurerm"
  version = "0.7.0"

  name                                  = local.bot_name
  location                              = "global"
  resource_group_name                   = azurerm_resource_group.main.name
  sku                                   = var.sku
  microsoft_app_id                      = var.microsoft_app_id
  endpoint                              = var.endpoint
  developer_app_insights_key            = azurerm_application_insights.main.instrumentation_key
  developer_app_insights_api_key        = azurerm_application_insights.main.instrumentation_key
  developer_app_insights_application_id = azurerm_application_insights.main.app_id
  tags                                  = local.tags
  kind                                  = "bot"
  enable_telemetry                      = false # The module requires telemetry off for the global Bot Service location.
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-bot-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}
