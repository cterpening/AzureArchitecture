mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {}

variables {
  project_name           = "sparkcheck"
  synapse_admin_password = "Local-Fixture-4!Only"
  resource_suffix        = "audit"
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
