mock_provider "azurerm" {}
mock_provider "random" {}

variables {
  project_name         = "audit"
  resource_suffix      = "test"
  synapse_sql_password = "SyntheticOnly-Audit123!"
}

run "analytical_container" {
  command = plan
  assert {
    condition = (
      azurerm_cosmosdb_sql_container.telemetry.partition_key_paths == tolist(["/deviceId"]) &&
      azurerm_cosmosdb_sql_container.telemetry.partition_key_kind == "Hash" &&
      azurerm_cosmosdb_sql_container.telemetry.partition_key_version == null &&
      azurerm_cosmosdb_sql_container.telemetry.throughput == 400 &&
      azurerm_cosmosdb_sql_container.telemetry.analytical_storage_ttl == -1 &&
      azurerm_cosmosdb_account.main.analytical_storage_enabled &&
      one(azurerm_cosmosdb_account.main.analytical_storage).schema_type == "WellDefined"
    )
    error_message = "Retain the single hash partition, throughput policy and indefinite analytical retention."
  }
  assert {
    condition = (
      azurerm_storage_account.main.is_hns_enabled &&
      azurerm_storage_account.main.allow_nested_items_to_be_public &&
      azurerm_storage_account.main.cross_tenant_replication_enabled &&
      length(azurerm_log_analytics_workspace.main) == 1 && length(azurerm_monitor_diagnostic_setting.cosmos) == 1
    )
    error_message = "Retain the ADLS Gen2 account policies and the default monitoring workspace and export."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.cosmos) == 0
    error_message = "Disabling monitoring must omit the workspace and diagnostic export."
  }
}
