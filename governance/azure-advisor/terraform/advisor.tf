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

# Advisor recommendation events in this resource group
resource "azurerm_monitor_activity_log_alert" "advisor" {
  name                = local.advisor_alert_name
  resource_group_name = azurerm_resource_group.main.name
  location            = "global"
  enabled             = true
  scopes              = [azurerm_resource_group.main.id]
  description         = "Alert when Azure Advisor generates a high-severity recommendation"

  criteria {
    category = "Recommendation"
  }

  action {
    action_group_id = azurerm_monitor_action_group.advisor.id
  }

  tags = local.tags
}
