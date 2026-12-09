mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {}

run "static_site_logs" {
  command = plan

  assert {
    condition = (
      azurerm_log_analytics_workspace.main[0].retention_in_days == var.log_retention_days &&
      toset([for log in azurerm_monitor_diagnostic_setting.main[0].enabled_log : log.category]) == toset(["StaticSiteDiagnosticLogs", "StaticSiteHttpLogs"]) &&
      length(azurerm_monitor_diagnostic_setting.main[0].metric) == 0
    )
    error_message = "The site must export its diagnostic and HTTP logs. Its platform metrics have no diagnostic-settings export."
  }
}

run "monitoring_disabled" {
  command = plan

  variables {
    enable_monitoring = false
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0
    )
    error_message = "Disabling monitoring must remove the workspace and site diagnostic setting."
  }
}
