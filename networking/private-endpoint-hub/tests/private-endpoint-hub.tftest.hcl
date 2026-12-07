mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000003"
      object_id = "00000000-0000-0000-0000-000000000004"
    }
  }
}
mock_provider "random" {}

variables {
  project_name    = "pehub"
  resource_suffix = "abc123"
}

override_resource {
  target          = azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net" }
}

override_resource {
  target          = azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net" }
}

run "default_resolver_and_dns" {
  command = plan

  assert {
    condition     = length(azurerm_private_dns_resolver.main) == 1 && length(azurerm_private_dns_resolver_inbound_endpoint.main) == 1 && length(azurerm_private_dns_resolver_outbound_endpoint.main) == 1
    error_message = "The default resolver must include both endpoints."
  }

  assert {
    condition     = one(azurerm_private_endpoint.storage_blob.private_dns_zone_group[0].private_dns_zone_ids) == azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"].id && one(azurerm_private_endpoint.key_vault.private_dns_zone_group[0].private_dns_zone_ids) == azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"].id
    error_message = "Blob and Key Vault must register with their own DNS zones."
  }
}

run "without_resolver_or_monitoring" {
  command = plan

  variables {
    enable_dns_resolver = false
    enable_monitoring   = false
  }

  assert {
    condition     = length(azurerm_private_dns_resolver.main) == 0 && length(azurerm_private_dns_resolver_inbound_endpoint.main) == 0 && length(azurerm_private_dns_resolver_outbound_endpoint.main) == 0 && length(azurerm_subnet.dns_inbound) == 0 && length(azurerm_subnet.dns_outbound) == 0
    error_message = "Turning off the resolver must omit both endpoints and their dedicated subnets."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.storage) == 0 && length(azurerm_monitor_diagnostic_setting.nsg_pe) == 0
    error_message = "Turning off monitoring must omit all diagnostics."
  }
}
