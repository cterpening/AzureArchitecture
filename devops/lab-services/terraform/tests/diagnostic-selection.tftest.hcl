mock_provider "azurerm" {}

variables { admin_password = "SyntheticOnly!1234" }

run "default_skips_export" {
  command = plan
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(data.azurerm_monitor_diagnostic_categories.workload) == 0 && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "An unverified resource must keep its workspace without a category request or export."
  }
}

run "selected_exports" {
  command = plan
  variables {
    resource_diagnostic_categories = { log_categories = ["ExampleLog"], metrics = ["ExampleMetric"] }
  }
  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category == "ExampleLog" && one(azurerm_monitor_diagnostic_setting.main[0].metric).category == "ExampleMetric"
    error_message = "Forward exactly the categories selected by the operator."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables {
    enable_monitoring              = false
    resource_diagnostic_categories = { log_groups = ["exampleGroup"] }
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(data.azurerm_monitor_diagnostic_categories.workload) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Turning off monitoring must skip the lookup, workspace and resource setting."
  }
}

run "reject_mixed_selection" {
  command = plan
  variables {
    resource_diagnostic_categories = { log_categories = ["ExampleLog"], log_groups = ["ExampleGroup"] }
  }
  expect_failures = [var.resource_diagnostic_categories]
}
