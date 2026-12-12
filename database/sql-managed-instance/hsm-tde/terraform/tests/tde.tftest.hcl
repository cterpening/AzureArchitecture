mock_provider "azurerm" {
  override_during = plan
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", tenant_id = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" }
  }
  mock_data "azurerm_resource_group" {
    defaults = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr" }
  }
}
mock_provider "azapi" {}
override_resource {
  target          = azapi_resource.primary
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Sql/managedInstances/contosotdeeast" }
}
override_resource {
  target          = azurerm_user_assigned_identity.sql["primary"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.ManagedIdentity/userAssignedIdentities/contosotdeeast-tde", principal_id = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" }
}
override_resource {
  target          = azapi_resource.secondary
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Sql/managedInstances/contosotdewest" }
}
override_resource {
  target          = azurerm_user_assigned_identity.sql["secondary"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.ManagedIdentity/userAssignedIdentities/contosotdewest-tde", principal_id = "bbbbbbbb-aaaa-aaaa-aaaa-aaaaaaaaaaaa" }
}
variables { settings = {
  "resource_group"    = "sql-dr",
  "hsm"               = "contosodrhsm",
  "hsm_group"         = "hsm-rg",
  "key_name"          = "sql-tde",
  "bootstrap_version" = "11111111111111111111111111111111",
  "active_version"    = "22222222222222222222222222222222",
  "versions" = [
    "11111111111111111111111111111111",
    "22222222222222222222222222222222"
  ],
  "failover_group"   = "contoso-tde-group",
  "entra_admin_name" = "SQL-DBAs",
  "entra_admin_id"   = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
  "workspace_id"     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.OperationalInsights/workspaces/sql-security",
  "primary" = {
    "name"          = "contosotdeeast",
    "location"      = "eastus2",
    "sql_subnet_id" = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/east/subnets/sql",
    "pe_subnet_id"  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/east/subnets/endpoints",
    "dns_zone_id"   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/private-dns-east/providers/Microsoft.Network/privateDnsZones/privatelink.managedhsm.azure.net"
  },
  "secondary" = {
    "name"          = "contosotdewest",
    "location"      = "westus2",
    "sql_subnet_id" = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/west/subnets/sql",
    "pe_subnet_id"  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/west/subnets/endpoints",
    "dns_zone_id"   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/private-dns-west/providers/Microsoft.Network/privateDnsZones/privatelink.managedhsm.azure.net"
  }
} }

run "bootstrap_network_and_identity" {
  command = plan
  assert {
    condition     = length(azapi_resource.primary) == 0 && length(azapi_resource.protector) == 0 && length(azurerm_user_assigned_identity.sql) == 2 && length(azurerm_private_endpoint.hsm) == 2 && azurerm_monitor_diagnostic_setting.hsm.log_analytics_workspace_id == var.settings.workspace_id && one(azurerm_private_endpoint.hsm["secondary"].private_dns_zone_group[0].private_dns_zone_ids) == var.settings.secondary.dns_zone_id
    error_message = "Prepare both regional identity and HSM endpoints and send the HSM audit log to the workspace."
  }
}
run "protected_pair" {
  command = plan
  variables { release = true }
  assert {
    condition     = azapi_resource.primary[0].body.properties.zoneRedundant && azapi_resource.secondary[0].body.properties.zoneRedundant && azapi_resource.secondary[0].body.properties.dnsZonePartner == azapi_resource.primary[0].id && azapi_resource.primary[0].body.properties.primaryUserAssignedIdentityId == azurerm_user_assigned_identity.sql["primary"].id && azapi_resource.secondary[0].body.properties.primaryUserAssignedIdentityId == azurerm_user_assigned_identity.sql["secondary"].id && azapi_resource.primary[0].body.properties.keyId == "https://contosodrhsm.managedhsm.azure.net/keys/sql-tde/22222222222222222222222222222222"
    error_message = "Provision both zone-redundant MIs with their regional key principals, selected CMK and a shared SQL DNS zone."
  }
  assert {
    condition     = length(azapi_resource.key) == 4 && alltrue([for reg in azapi_resource.key : startswith(reg.body.properties.uri, "https://contosodrhsm.managedhsm.azure.net/keys/sql-tde/") && reg.body.properties.serverKeyType == "AzureKeyVault"]) && alltrue([for p in azapi_resource.protector : p.body.properties.serverKeyName == "contosodrhsm_sql-tde_22222222222222222222222222222222" && p.body.properties.autoRotationEnabled == false]) && length(azapi_resource.protector) == 2
    error_message = "Register both versions on both MIs and set the same active protector on both."
  }
  assert {
    condition     = azurerm_mssql_managed_instance_failover_group.pair[0].managed_instance_id == azapi_resource.primary[0].id && azurerm_mssql_managed_instance_failover_group.pair[0].partner_managed_instance_id == azapi_resource.secondary[0].id && azurerm_mssql_managed_instance_failover_group.pair[0].read_write_endpoint_failover_policy[0].mode == "Manual"
    error_message = "Pair the correct primaries and require customer-managed failover."
  }
}
run "reject_missing_recovery_key" {
  command = plan
  variables { settings = merge(var.settings, { versions = [var.settings.active_version] }) }
  expect_failures = [var.settings]
}
run "reject_shared_zone" {
  command = plan
  variables { settings = merge(var.settings, { secondary = merge(var.settings.secondary, { dns_zone_id = var.settings.primary.dns_zone_id }) }) }
  expect_failures = [var.settings]
}
run "reject_same_region" {
  command = plan
  variables { settings = merge(var.settings, { secondary = merge(var.settings.secondary, { location = var.settings.primary.location }) }) }
  expect_failures = [var.settings]
}
