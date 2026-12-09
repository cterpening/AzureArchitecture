mock_provider "azurerm" {}

variables {
  sql_admin_password = "Local-Fixture-4!Only"
}

run "spark_default" {
  command = plan
  assert {
    condition = (
      one(azurerm_monitor_diagnostic_setting.adf[0].enabled_metric).category == "AllMetrics" &&
      azurerm_monitor_diagnostic_setting.adf[0].name == "diag-adf" &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 30
    )
    error_message = "ADF diagnostics must export AllMetrics and retain the workspace's 30-day policy."
  }
  assert {
    condition     = azurerm_synapse_spark_pool.main.spark_version == "3.5"
    error_message = "Workloads require supported Spark 3.5."
  }
}

run "spark_without_diagnostics" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.adf) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring must omit the diagnostic setting and its workspace."
  }
  assert {
    condition     = azurerm_synapse_spark_pool.main.spark_version == "3.5"
    error_message = "Workloads require supported Spark 3.5."
  }
}
