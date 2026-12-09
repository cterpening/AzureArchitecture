resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_application_insights" "main" {
  name                = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# TODO: Add azurerm_monitor_diagnostic_setting blocks here for each resource
# that supports diagnostics (Storage, Key Vault, Service Bus, etc.).
#
# Example:
#
# resource "azurerm_monitor_diagnostic_setting" "example" {
#   name                       = "diag-example-${var.project_name}-${var.environment}"
#   target_resource_id         = azurerm_<resource_type>.main.id
#   log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
#
#   enabled_log { category = "..." }
#   metric { category = "AllMetrics" enabled = true }
# }
# ---------------------------------------------------------------------------
