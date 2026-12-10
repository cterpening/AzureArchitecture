mock_provider "azurerm" {}
mock_provider "random" {}

override_data {
  target          = data.azurerm_client_config.current
  override_during = plan
  values = {
    object_id = "00000000-0000-4000-8000-000000000002"
  }
}

variables {
  project_name = "capacity"
}

override_data {
  target          = data.azurerm_monitor_diagnostic_categories.workload
  override_during = plan
  values = {
    metrics = ["AllMetrics"]
  }
}

run "default_has_no_report_container" {
  command = plan
  assert {
    condition     = length(azurerm_storage_container.capacity_reports) == 0 && azurerm_storage_container.test_scripts.name == "test-scripts"
    error_message = "The default must keep the original script container only."
  }
}

run "private_reports_without_monitoring" {
  command = plan
  variables {
    enable_capacity_reports = true
    enable_monitoring       = false
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      azurerm_storage_container.capacity_reports[0].name == "capacity-reports" &&
      azurerm_storage_container.capacity_reports[0].container_access_type == "private" &&
      azurerm_storage_container.capacity_reports[0].metadata.profile == "product-lookup-v1"
    )
    error_message = "Reports require a private, versioned container and can run independently of Log Analytics."
  }
}
