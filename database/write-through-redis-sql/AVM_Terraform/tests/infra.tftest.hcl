mock_provider "modtm" {}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000003" }
  }
  mock_data "azurerm_resource_group" { defaults = { name = "rg-write-through", location = "eastus2" } }
}
mock_provider "azapi" {}
variables {
  resource_group_name  = "rg-write-through"
  prefix               = "wtcatalogdev"
  api_audience         = "00000000-0000-0000-0000-000000000001"
  sql_admin_group_id   = "00000000-0000-0000-0000-000000000002"
  sql_admin_group_name = "sql-catalog-operators"
}

run "private_coordinator" {
  command = plan
  assert {
    condition = (
      azurerm_mssql_database.catalog.sku_name == "S0" && nonsensitive(module.sql_sql.resource.azuread_administrator)[0].azuread_authentication_only &&
      !nonsensitive(module.sql_sql.resource.public_network_access_enabled) && nonsensitive(module.sql_sql.resource.connection_policy) == "Proxy" &&
      azurerm_managed_redis.cache.sku_name == "Balanced_B3" && azurerm_managed_redis.cache.high_availability_enabled &&
      azurerm_managed_redis.cache.public_network_access == "Disabled" && !azurerm_managed_redis.cache.default_database[0].access_keys_authentication_enabled &&
      azurerm_managed_redis.cache.default_database[0].client_protocol == "Encrypted" && length(azapi_resource.redis_user) == 2 &&
      !azurerm_linux_function_app.worker.public_network_access_enabled && azurerm_linux_function_app.worker.storage_uses_managed_identity &&
      !azurerm_storage_account.host.shared_access_key_enabled && azurerm_linux_web_app.api.https_only && azurerm_linux_function_app.worker.https_only &&
      azurerm_linux_function_app.worker.app_settings["API_AUDIENCE"] == var.api_audience && contains(keys(azurerm_linux_web_app.api.app_settings), "COORDINATOR_URL") &&
      length(azurerm_private_endpoint.data) == 3 && azurerm_private_endpoint.data["redis"].private_service_connection[0].subresource_names[0] == "redisEnterprise" &&
      azurerm_private_endpoint.data["sql"].private_service_connection[0].subresource_names[0] == "sqlServer" &&
      azurerm_private_endpoint.data["worker"].private_service_connection[0].subresource_names[0] == "sites" &&
      azurerm_private_dns_zone.data["worker"].name == "privatelink.azurewebsites.net" && length(azurerm_monitor_diagnostic_setting.workload) == 4
    )
    error_message = "Verify the Entra-only database, managed cache, private coordinator, DNS and monitoring."
  }
}
run "reduce_fixed_costs" {
  command = plan
  variables {
    enable_monitoring        = false
    enable_high_availability = false
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.workload) == 0 && length(azurerm_log_analytics_workspace.main) == 0 && !azurerm_managed_redis.cache.high_availability_enabled && length(azurerm_private_endpoint.data) == 3 && azurerm_mssql_database.catalog.name == "catalog"
    error_message = "Disabling monitoring and Redis HA preserves the private SQL and cache data path."
  }
}
run "reject_admin_name_as_id" {
  command = plan
  variables { sql_admin_group_id = "display-name" }
  expect_failures = [var.sql_admin_group_id]
}
