mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000003" }
  }
  mock_data "azurerm_resource_group" {
    defaults = { name = "rg-cache-test", location = "eastus2" }
  }
}
mock_provider "azapi" {}
variables {
  resource_group_name = "rg-cache-test"
  prefix              = "cachetest"
  api_audience        = "00000000-0000-0000-0000-000000000001"
  pg_admin_object_id  = "00000000-0000-0000-0000-000000000002"
  pg_admin_group_name = "CacheDemoAdmins"
}
run "private_data_services" {
  command = plan
  assert {
    condition = (azurerm_managed_redis.cache.sku_name == "Balanced_B3" &&
      azurerm_managed_redis.cache.public_network_access == "Disabled" &&
      !azurerm_managed_redis.cache.default_database[0].access_keys_authentication_enabled &&
      azurerm_managed_redis.cache.default_database[0].client_protocol == "Encrypted" &&
      azurerm_managed_redis.cache.high_availability_enabled &&
      !azurerm_postgresql_flexible_server.source.public_network_access_enabled &&
      azurerm_postgresql_flexible_server.source.authentication[0].active_directory_auth_enabled &&
      !azurerm_postgresql_flexible_server.source.authentication[0].password_auth_enabled &&
      azurerm_postgresql_flexible_server.source.high_availability[0].mode == "ZoneRedundant" &&
    azurerm_postgresql_flexible_server_active_directory_administrator.bootstrap.principal_type == "Group")
    error_message = "The data plane requires private TLS services, Entra identities and HA."
  }
  assert {
    condition = (length(azurerm_private_endpoint.data) == 2 &&
      azurerm_private_endpoint.data["postgres"].private_service_connection[0].subresource_names[0] == "postgresqlServer" &&
      azurerm_private_dns_zone.data["postgres"].name == "privatelink.postgres.database.azure.com" &&
      azurerm_private_endpoint.data["redis"].private_service_connection[0].subresource_names[0] == "redisEnterprise" &&
      azurerm_private_dns_zone.data["redis"].name == "privatelink.redis.azure.net" &&
      azurerm_linux_web_app.api.app_settings["PGUSER"] == "cachetest-api" &&
      azurerm_linux_web_app.api.https_only && azurerm_linux_web_app.api.identity[0].type == "SystemAssigned" &&
      length(azurerm_monitor_diagnostic_setting.workload) == 3 &&
    one(azurerm_monitor_diagnostic_setting.workload["source"].enabled_log).category == "PostgreSQLLogs")
    error_message = "Verify private endpoints and zones, runtime principal, and diagnostic contracts."
  }
}
run "dev_reduces_capacity" {
  command = plan
  variables {
    enable_high_availability = false
    enable_monitoring        = false
  }
  assert {
    condition = (!azurerm_managed_redis.cache.high_availability_enabled &&
      length(azurerm_postgresql_flexible_server.source.high_availability) == 0 &&
    length(azurerm_monitor_diagnostic_setting.workload) == 0 && length(azurerm_log_analytics_workspace.main) == 0)
    error_message = "Dev switches must cover both data services and monitoring exports."
  }
}
run "reject_invalid_admin" {
  command = plan
  variables { pg_admin_object_id = "demo" }
  expect_failures = [var.pg_admin_object_id]
}
