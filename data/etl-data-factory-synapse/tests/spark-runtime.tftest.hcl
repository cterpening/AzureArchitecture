mock_provider "azurerm" {}

variables {
  sql_admin_password = "Local-Fixture-4!Only"
}

run "spark_default" {
  command = plan
  assert {
    condition     = azurerm_synapse_spark_pool.main.spark_version == "3.5"
    error_message = "Workloads require supported Spark 3.5."
  }
}

run "spark_without_diagnostics" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = azurerm_synapse_spark_pool.main.spark_version == "3.5"
    error_message = "Workloads require supported Spark 3.5."
  }
}
