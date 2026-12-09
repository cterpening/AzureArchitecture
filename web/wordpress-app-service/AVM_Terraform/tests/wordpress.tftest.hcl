mock_provider "time" {}
mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    defaults = {
      id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site"
      name     = "rg-site"
      location = "eastus"
    }
  }
}
variables {
  resource_group_name  = "rg-site"
  name_prefix          = "wptest123"
  bootstrap_vault_name = "kv-test"
  mysql_admin_password = "FakeValue-OnlyForMock-42!"
  admin_email          = "test@example.com"
  owner                = "web"
  cost_center          = "test"
}
run "private_installation" {
  command = plan
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.site) == 0 && azurerm_service_plan.site.tags.ManagedBy == "Terraform"
    error_message = "The default must have CAF ownership metadata and opt-in diagnostic export."
  }
  assert {
    condition     = !module.site_site.resource.body.properties.siteConfig.vnetRouteAllEnabled && !module.site_site.resource.body.properties.enabled && module.site_site.resource.body.properties.publicNetworkAccess == "Disabled" && module.site_site.resource.body.properties.httpsOnly && length(azurerm_cdn_frontdoor_profile.site) == 0
    error_message = "New installations must be stopped and private until bootstrapped."
  }
  assert {
    condition     = azurerm_mysql_flexible_server.site.public_network_access == "Disabled" && azurerm_mysql_flexible_server.site.version == "8.4" && azurerm_mysql_flexible_database.site.name == "wordpress" && length(azurerm_mysql_flexible_server.site.high_availability) == 0
    error_message = "The database must be private MySQL 8.4 with an initialized database."
  }
  assert {
    condition     = azurerm_private_endpoint.site["mysql"].private_service_connection[0].subresource_names[0] == "mysqlServer" && azurerm_private_endpoint.site["app"].private_service_connection[0].subresource_names[0] == "sites" && length(azurerm_private_dns_zone_virtual_network_link.site) == 2
    error_message = "Both data and app endpoints require private networking and DNS."
  }
  assert {
    condition     = local.site_site_app_settings["DATABASE_USERNAME"] == "wpapp" && local.site_site_app_settings["WEBSITES_ENABLE_APP_SERVICE_STORAGE"] == "true" && startswith(local.site_site_app_settings["DATABASE_PASSWORD"], "@Microsoft.KeyVault(") && length(azurerm_role_assignment.bootstrap) == 2
    error_message = "Use a scoped database login, persisted site files and Key Vault references."
  }
}
run "published_with_standby" {
  command = plan
  variables {
    route_all_traffic_via_vnet = true
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-logs/providers/Microsoft.OperationalInsights/workspaces/test"
    enable_front_door          = true
    edge_admin_cidrs           = ["192.0.2.12/32"]
    enable_database_ha         = true
    backup_retention_days      = 14
    worker_count               = 2
    site_enabled               = true
  }
  assert {
    condition     = contains([for log in azurerm_monitor_diagnostic_setting.site[0].enabled_log : log.category], "AppServiceHTTPLogs")
    error_message = "An existing workspace must receive site diagnostics."
  }
  assert {
    condition     = module.site_site.resource.body.properties.siteConfig.vnetRouteAllEnabled && module.site_site.resource.body.properties.enabled && azurerm_service_plan.site.worker_count == 2 && azurerm_mysql_flexible_server.site.high_availability[0].mode == "SameZone" && azurerm_mysql_flexible_server.site.backup_retention_days == 14
    error_message = "The running variation must honor worker count, standby and backup preferences."
  }
  assert {
    condition     = azurerm_cdn_frontdoor_profile.site[0].sku_name == "Premium_AzureFrontDoor" && azurerm_cdn_frontdoor_origin.site[0].private_link[0].target_type == "sites" && azurerm_cdn_frontdoor_route.site[0].forwarding_protocol == "HttpsOnly" && length(azurerm_cdn_frontdoor_security_policy.site) == 1
    error_message = "Publishing requires a private Premium origin, HTTPS route and WAF association."
  }
  assert {
    condition     = azurerm_cdn_frontdoor_firewall_policy.site[0].mode == "Prevention" && length(one(azurerm_cdn_frontdoor_firewall_policy.site[0].custom_rule).match_condition) == 2 && length(azurerm_cdn_frontdoor_route.site[0].cache) == 0
    error_message = "Protect admin paths and leave personalized responses uncached."
  }
}
run "reject_small_network" {
  command = plan
  variables { network_cidr = "10.0.0.0/27" }
  expect_failures = [var.network_cidr]
}
