mock_provider "azurerm" {
  mock_data "azurerm_monitor_diagnostic_categories" {
    defaults = {
      log_category_groups = ["exampleGroup"]
      metrics             = ["ExampleMetric"]
    }
  }
}

run "advertised_group_and_metric_on_legacy_lab_plan" {
  command = plan
  variables {
    resource_diagnostic_categories = { log_groups = ["exampleGroup"], metrics = ["ExampleMetric"] }
  }
  assert {
    condition = (
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "exampleGroup" &&
      one(azurerm_monitor_diagnostic_setting.main[0].metric).category == "ExampleMetric" &&
      one(azurerm_monitor_diagnostic_setting.main[0].metric).enabled
    )
    error_message = "The AzureRM 3 lab plan must enable the advertised metric and log group."
  }
}

run "unadvertised_lab_metric" {
  command = plan
  variables {
    resource_diagnostic_categories = { metrics = ["AllMetrics"] }
  }
  expect_failures = [azurerm_monitor_diagnostic_setting.main[0]]
}
