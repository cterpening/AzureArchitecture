# Azure Advisor — Action group + Advisor alerts

resource "azurerm_log_analytics_workspace" "this" {
  name                = local.log_workspace_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_action_group" "advisor" {
  name                = local.action_group_name
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "advisor"

  email_receiver {
    name          = "advisor-email"
    email_address = var.alert_email
  }

  tags = local.tags
}

# Azure Advisor Alert — High severity recommendations
module "advisor_advisor" {
  source  = "Azure/avm-res-insights-activitylogalert/azurerm"
  version = "0.2.0"

  name             = local.advisor_alert_name
  tags             = local.tags
  enable_telemetry = var.enable_avm_telemetry
  parent_id        = azurerm_resource_group.main.id
  location         = "global"
  description      = "Alert when Azure Advisor generates a high-severity recommendation"
  scopes           = [azurerm_resource_group.main.id]
  condition        = { all_of = [{ field = "category", equals = "Recommendation" }] }
  action_groups    = { advisor = { action_group_id = azurerm_monitor_action_group.advisor.id } }
}
