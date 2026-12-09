mock_provider "azurerm" {
  mock_data "azurerm_monitor_diagnostic_categories" {
    defaults = {
      log_category_types  = ["ExampleLog"]
      log_category_groups = ["exampleGroup"]
      metrics             = ["ExampleMetric"]
    }
  }
}

run "advertised_group_and_metric" {
  command = plan
  variables {
    resource_diagnostic_categories = { log_groups = ["exampleGroup"], metrics = ["ExampleMetric"] }
  }
  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "exampleGroup" && one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "ExampleMetric"
    error_message = "Use the confirmed group and metric."
  }
}

run "unadvertised_metric" {
  command = plan
  variables {
    resource_diagnostic_categories = { metrics = ["AllMetrics"] }
  }
  expect_failures = [azurerm_monitor_diagnostic_setting.main[0]]
}
