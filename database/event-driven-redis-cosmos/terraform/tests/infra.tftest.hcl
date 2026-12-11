mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    defaults = { name = "rg-cache-test", location = "eastus2" }
  }
}
mock_provider "azapi" {}
variables {
  resource_group_name = "rg-cache-test"
  api_audience        = "00000000-0000-0000-0000-000000000001"
  prefix              = "cachetest"
}
run "private_cache_and_feed" {
  command = plan
  override_resource {
    target          = azurerm_virtual_network.main
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-cache-test/providers/Microsoft.Network/virtualNetworks/cachetest-vnet" }
  }
  override_resource {
    target          = azurerm_private_dns_zone.data["redis"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-cache-test/providers/Microsoft.Network/privateDnsZones/privatelink.redis.azure.net" }
  }
  override_resource {
    target          = azurerm_private_dns_zone.data["cosmos"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-cache-test/providers/Microsoft.Network/privateDnsZones/privatelink.documents.azure.com" }
  }
  assert {
    condition = alltrue([
      for key, link in azurerm_private_dns_zone_virtual_network_link.link :
      link.private_dns_zone_id == azurerm_private_dns_zone.data[key].id &&
      link.virtual_network_id == azurerm_virtual_network.main.id && !link.registration_enabled
    ])
    error_message = "Keep the private zone IDs paired with their own VNet links for DNS resolution."
  }
  assert {
    condition = (length(azurerm_monitor_diagnostic_setting.workload) == 4 &&
      one(azurerm_monitor_diagnostic_setting.workload["source"].enabled_log).category == "DataPlaneRequests" &&
      length(azurerm_monitor_diagnostic_setting.workload["source"].enabled_metric) == 0 &&
    one(azurerm_monitor_diagnostic_setting.workload["cache"].enabled_metric).category == "AllMetrics")
    error_message = "Export source request logs, compute telemetry and Redis metrics to the workspace."
  }
  assert {
    condition = (azurerm_managed_redis.cache.sku_name == "Balanced_B3" &&
      azurerm_managed_redis.cache.high_availability_enabled && azurerm_managed_redis.cache.public_network_access == "Disabled" &&
      azurerm_managed_redis.cache.default_database[0].clustering_policy == "EnterpriseCluster" &&
      azurerm_managed_redis.cache.default_database[0].eviction_policy == "VolatileLRU" &&
      !azurerm_managed_redis.cache.default_database[0].access_keys_authentication_enabled &&
    azurerm_managed_redis.cache.default_database[0].client_protocol == "Encrypted")
    error_message = "Managed Redis must protect the persistent version fence and use private, Entra-authenticated TLS."
  }
  assert {
    condition = (!azurerm_cosmosdb_account.source.public_network_access_enabled && !azurerm_cosmosdb_account.source.local_authentication_enabled &&
      azurerm_cosmosdb_account.source.consistency_policy[0].consistency_level == "Strong" &&
      azurerm_cosmosdb_sql_container.containers["items"].partition_key_paths[0] == "/tenantId" &&
      azurerm_cosmosdb_sql_container.containers["leases"].partition_key_paths[0] == "/id" &&
    azurerm_cosmosdb_sql_container.containers["failures"].partition_key_paths[0] == "/tenantId")
    error_message = "Verify the source, leases, failure store and single authoritative read region."
  }
  assert {
    condition = (length(azurerm_private_endpoint.data) == 2 &&
      azurerm_private_dns_zone.data["redis"].name == "privatelink.redis.azure.net" &&
      azurerm_private_endpoint.data["redis"].private_service_connection[0].subresource_names[0] == "redisEnterprise" &&
      azurerm_private_endpoint.data["cosmos"].private_service_connection[0].subresource_names[0] == "Sql" &&
      length(azurerm_cosmosdb_sql_role_assignment.apps) == 4 && length(azapi_resource.redis_user) == 2 &&
      azurerm_linux_function_app.worker.storage_uses_managed_identity && azurerm_linux_function_app.worker.site_config[0].always_on &&
      azurerm_linux_web_app.api.app_settings["API_AUDIENCE"] == var.api_audience &&
    length(azurerm_application_insights.main) == 1 && length(azurerm_log_analytics_workspace.main) == 1)
    error_message = "Verify private routing, service grants, API authentication settings and monitoring."
  }
}
run "single_node_without_telemetry" {
  command = plan
  variables {
    enable_monitoring        = false
    enable_high_availability = false
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.workload) == 0
    error_message = "Diagnostic settings must follow monitoring opt-out."
  }
  assert {
    condition = (!azurerm_managed_redis.cache.high_availability_enabled && length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_application_insights.main) == 0 && !contains(keys(azurerm_linux_web_app.api.app_settings), "APPLICATIONINSIGHTS_CONNECTION_STRING") &&
    length(azurerm_private_endpoint.data) == 2 && length(azurerm_cosmosdb_sql_container.containers) == 3)
    error_message = "The opt-outs must retain private endpoints and feed storage."
  }
}
