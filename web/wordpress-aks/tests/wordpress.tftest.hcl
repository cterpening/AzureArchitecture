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
  resource_group_name        = "rg-site"
  name_prefix                = "wpaks123"
  vault_name                 = "kv-wpaks"
  mysql_admin_password       = "FakeValue-OnlyForMock-42!"
  aks_oidc_issuer_url        = "https://example.invalid/issuer/"
  private_endpoint_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.Network/virtualNetworks/akseast/subnets/private-endpoints"
  owner                      = "web"
  cost_center                = "test"
}
run "private_default" {
  command = plan
  assert {
    condition     = azurerm_mysql_flexible_server.site.public_network_access == "Disabled" && azurerm_mysql_flexible_server.site.version == "8.4" && azurerm_mysql_flexible_database.site.name == "wordpress"
    error_message = "Provision the private MySQL database consumed by WordPress."
  }
  assert {
    condition     = length(azurerm_private_dns_zone_virtual_network_link.site) == 1 && azurerm_private_endpoint.site.private_service_connection[0].subresource_names[0] == "mysqlServer"
    error_message = "Default connectivity requires a linked private MySQL DNS zone and endpoint."
  }
  assert {
    condition     = azurerm_federated_identity_credential.site.subject == "system:serviceaccount:wordpress:wordpress" && length(azurerm_role_assignment.site) == 2 && alltrue([for grant in azurerm_role_assignment.site : grant.role_definition_name == "Key Vault Secrets User"])
    error_message = "The workload identity needs two scoped read grants."
  }
  assert {
    condition     = azurerm_mysql_flexible_server.site.tags.ManagedBy == "Terraform" && length(azurerm_mysql_flexible_server.site.high_availability) == 0 && length(azurerm_monitor_diagnostic_setting.site) == 0
    error_message = "Keep failover and metric export opt-in."
  }
}
run "shared_dns_and_standby" {
  command = plan
  variables {
    existing_mysql_dns_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/privateDnsZones/privatelink.mysql.database.azure.com"
    enable_database_ha         = true
    backup_retention_days      = 14
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-logs/providers/Microsoft.OperationalInsights/workspaces/demo"
  }
  assert {
    condition     = length(azurerm_private_dns_zone.site) == 0 && azurerm_private_endpoint.site.private_dns_zone_group[0].private_dns_zone_ids[0] == var.existing_mysql_dns_zone_id
    error_message = "Use the existing zone without creating or relinking one."
  }
  assert {
    condition     = azurerm_mysql_flexible_server.site.high_availability[0].mode == "SameZone" && azurerm_mysql_flexible_server.site.backup_retention_days == 14 && length(azurerm_monitor_diagnostic_setting.site) == 1
    error_message = "Honor the configured availability, backups and observability."
  }
}
run "reject_wrong_subnet" {
  command = plan
  variables { private_endpoint_subnet_id = "/invalid" }
  expect_failures = [var.private_endpoint_subnet_id]
}
