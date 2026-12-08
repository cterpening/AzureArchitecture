# ---------------------------------------------------------------------------
# The machine learning workspace requires Application Insights and its backing workspace.
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_application_insights" "main" {
  name                = local.appi_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "other"
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "aml" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-aml"
  target_resource_id         = azurerm_machine_learning_workspace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AmlComputeClusterEvent"
  }
  enabled_log {
    category = "AmlComputeJobEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
moved {
  from = azurerm_application_insights.main[0]
  to   = azurerm_application_insights.main
}

moved {
  from = azurerm_log_analytics_workspace.main[0]
  to   = azurerm_log_analytics_workspace.main
}
