# ============================================================================
# Logic Apps Resources
# ============================================================================

# Logic App (if enabled)
resource "azurerm_logic_app_workflow" "main" {
  count               = var.enable_logic_apps ? 1 : 0
  name                = "logic-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  
  identity {
    type = "SystemAssigned"
  }
  
  tags = local.common_tags
}