resource "azurerm_automation_account" "main" {
  count = var.enable_update_management ? 1 : 0

  name                = local.automation_account_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "Basic"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_log_analytics_linked_service" "automation" {
  count = var.enable_monitoring && var.enable_update_management ? 1 : 0

  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  read_access_id      = azurerm_automation_account.main[0].id
}

resource "azurerm_role_assignment" "automation_contributor" {
  count = var.enable_update_management ? 1 : 0

  scope                = azurerm_resource_group.main.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_automation_account.main[0].identity[0].principal_id
}
