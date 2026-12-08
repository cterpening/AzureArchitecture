# ---------------------------------------------------------------------------
# Optional CAF monitoring — controlled by var.enable_monitoring (default: true)
# Set enable_monitoring = false to deploy without Log Analytics / diagnostics.
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-chaos-studio"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-chaos-studio"
  target_resource_id         = "${azurerm_resource_group.this.id}/providers/Microsoft.Chaos/experiments/${local.experiment_name}"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ExperimentOrchestration"
  }

  depends_on = [azurerm_resource_group_template_deployment.chaos_experiment]
}
