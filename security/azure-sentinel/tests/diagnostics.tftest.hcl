mock_provider "azurerm" {}

override_resource {
  target          = azurerm_log_analytics_workspace.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/sentineltest"
  }
}

run "sentinel_health_export" {
  command = plan
  assert {
    condition = (
      azurerm_monitor_diagnostic_setting.main[0].target_resource_id == "${azurerm_log_analytics_workspace.main.id}/providers/Microsoft.SecurityInsights/settings/SentinelHealth" &&
      azurerm_monitor_diagnostic_setting.main[0].log_analytics_workspace_id == azurerm_log_analytics_workspace.main.id &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "allLogs" &&
      length(azurerm_monitor_diagnostic_setting.main[0].enabled_metric) == 0
    )
    error_message = "Sentinel health and auditing must target the workspace health settings extension."
  }
}

run "sentinel_stays_onboarded_without_export" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition = (
      azurerm_sentinel_log_analytics_workspace_onboarding.main.workspace_id == azurerm_log_analytics_workspace.main.id &&
      length(azurerm_monitor_diagnostic_setting.main) == 0
    )
    error_message = "Turning off the health export must retain the workspace used by Sentinel."
  }
}
