mock_provider "azurerm" {
  mock_resource "azurerm_cosmosdb_sql_container" {
    # Stand in for the existing throughput. An explicit container setting would override this value.
    override_during = plan
    defaults        = { throughput = 500 }
  }
}

variables {
  sql_admin_password = "SyntheticOnly-Audit123!"
}

run "analytical_container" {
  command = plan
  assert {
    condition = (
      azurerm_cosmosdb_sql_container.main.partition_key_paths == tolist(["/id"]) &&
      azurerm_cosmosdb_sql_container.main.partition_key_kind == "Hash" &&
      azurerm_cosmosdb_sql_container.main.partition_key_version == null &&
      azurerm_cosmosdb_sql_container.main.throughput == 500 &&
      azurerm_cosmosdb_sql_container.main.analytical_storage_ttl == -1 &&
      azurerm_cosmosdb_account.main.analytical_storage_enabled
    )
    error_message = "Retain the single hash partition, throughput policy and indefinite analytical retention."
  }
  assert {
    condition = (
      azurerm_storage_account.main.is_hns_enabled &&
      azurerm_storage_account.main.allow_nested_items_to_be_public &&
      azurerm_storage_account.main.cross_tenant_replication_enabled &&
      length(azurerm_log_analytics_workspace.main) == 1 && length(azurerm_monitor_diagnostic_setting.main) == 1
    )
    error_message = "Retain the ADLS Gen2 account policies and the default monitoring workspace and export."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Disabling monitoring must omit the workspace and diagnostic export."
  }
}
