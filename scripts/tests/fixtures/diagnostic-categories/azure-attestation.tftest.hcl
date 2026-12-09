mock_provider "azurerm" {}

run "metric_advertised" {
  command = plan

  override_data {
    target          = data.azurerm_monitor_diagnostic_categories.workload[0]
    values          = { metrics = ["AllMetrics"] }
  }

  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.main[0].enabled_metric) == 1 &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "allLogs" &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "Export the resource's advertised categories while retaining its documented telemetry."
  }
}

run "metric_absent" {
  command = plan

  override_data {
    target          = data.azurerm_monitor_diagnostic_categories.workload[0]
    values          = { metrics = [] }
  }

  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.main[0].enabled_metric) == 0 &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "allLogs"
    )
    error_message = "Export the resource's advertised categories while retaining its documented telemetry."
  }
}

run "monitoring_disabled" {
  command = plan

  variables { enable_monitoring = false }

  assert {
    condition = (
      length(data.azurerm_monitor_diagnostic_categories.workload) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "Monitoring opt-out must skip the lookup, export and workspace."
  }
}
