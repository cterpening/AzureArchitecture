mock_provider "azurerm" {}

run "log_advertised" {
  command = plan

  override_data {
    target          = data.azurerm_monitor_diagnostic_categories.workload[0]
    values          = { log_category_types = ["ReadSuccess", "WriteFailed"] }
  }

  assert {
    condition = (
      toset([for item in azurerm_monitor_diagnostic_setting.main[0].enabled_log : item.category]) == toset(["ReadSuccess", "WriteFailed"]) &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "Export the resource's advertised categories while retaining its documented telemetry."
  }
}

run "log_absent" {
  command = plan

  override_data {
    target          = data.azurerm_monitor_diagnostic_categories.workload[0]
    values          = { log_category_types = [] }
  }

  assert {
    condition = (
      toset([for item in azurerm_monitor_diagnostic_setting.main[0].enabled_log : item.category]) == toset([]) &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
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
