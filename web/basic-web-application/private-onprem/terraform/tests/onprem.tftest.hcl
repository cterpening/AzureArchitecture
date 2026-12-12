mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-4000-8000-000000000001" }
  }
  mock_data "azurerm_virtual_network" {
    defaults = { id = "/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/hub/providers/Microsoft.Network/virtualNetworks/hub" }
  }
  mock_data "azurerm_private_dns_zone" {
    defaults = { id = "/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/example.test" }
  }
}
variables {
  name        = "onpremtest"
  location    = "eastus2"
  onprem_cidr = "192.168.10.0/24"
  sql_admin   = { login = "Private SQL Administrators", object_id = "00000000-0000-4000-8000-000000000002" }
  hub         = { resource_group = "hub", vnet_name = "hub", firewall_ip = "10.1.0.4", resolver_ip = "10.1.1.4", rule_group_priority = 450, firewall_policy_id = "/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/hub/providers/Microsoft.Network/firewallPolicies/hub" }
}
run "transit_private_app_and_dependencies" {
  command = plan
  assert {
    condition     = length(azurerm_virtual_network_peering.hub_to_spoke) == 2 && alltrue([for peer in azurerm_virtual_network_peering.hub_to_spoke : peer.allow_gateway_transit && peer.allow_forwarded_traffic]) && alltrue([for peer in azurerm_virtual_network_peering.spoke_to_hub : peer.use_remote_gateways && peer.allow_forwarded_traffic])
    error_message = "Both spokes must consume gateway transit and forward traffic through the hub."
  }
  assert {
    condition     = !azurerm_linux_web_app.main.public_network_access_enabled && azurerm_linux_web_app.main.https_only && azurerm_linux_web_app.main.site_config[0].vnet_route_all_enabled && azurerm_linux_web_app.main.identity[0].type == "SystemAssigned" && !azurerm_linux_web_app.main.webdeploy_publish_basic_authentication_enabled && !azurerm_mssql_server.data.public_network_access_enabled && azurerm_mssql_server.data.connection_policy == "Proxy" && azurerm_mssql_server.data.azuread_administrator[0].azuread_authentication_only && azurerm_storage_account.data.public_network_access == "Disabled" && !azurerm_storage_account.data.shared_access_key_enabled && !azurerm_key_vault.data.public_network_access_enabled
    error_message = "Keep private ingress, authenticated deployment and private Entra-only data access."
  }
  assert {
    condition     = length(azurerm_private_dns_zone.target) == 4 && length(azurerm_private_dns_zone_virtual_network_link.target) == 12 && toset(flatten([for target in azurerm_private_endpoint.target : target.private_service_connection[0].subresource_names])) == toset(["sites", "sqlServer", "blob", "vault"]) && alltrue([for sn in azurerm_subnet.endpoints : sn.private_endpoint_network_policies == "Enabled"])
    error_message = "Public hostnames must resolve across the resolver hub and both spokes to the intended four private endpoints."
  }
  assert {
    condition     = one(azurerm_route_table.integration.route).address_prefix == local.data_subnet && one(azurerm_route_table.integration.route).next_hop_in_ip_address == var.hub.firewall_ip && one([for rule in azurerm_network_security_group.endpoints["data"].security_rule : rule.source_address_prefix if rule.access == "Allow"]) == "10.1.0.4/32" && one([for rule in azurerm_network_security_group.endpoints["ingress"].security_rule : rule.source_address_prefix if rule.access == "Allow"]) == var.onprem_cidr && alltrue([for nsg in azurerm_network_security_group.endpoints : one([for rule in nsg.security_rule : rule.priority if rule.access == "Deny"]) == 200])
    error_message = "Permit private data traffic from the firewall, on-premises HTTPS to the web endpoint, and deny other inbound traffic."
  }
  assert {
    condition     = one(azurerm_firewall_policy_rule_collection_group.data.application_rule_collection).action == "Allow" && toset(flatten([for rule in one(azurerm_firewall_policy_rule_collection_group.data.application_rule_collection).rule : [for proto in rule.protocols : proto.port]])) == toset([443, 1433]) && toset([for role in azurerm_role_assignment.app : role.role_definition_name]) == toset(["Storage Blob Data Reader", "Key Vault Reader"]) && output.forwarding == { zone = "azurewebsites.net", resolver = var.hub.resolver_ip }
    error_message = "Use the exact resolver forwarding suffix, supervised FQDN protocols and least privilege."
  }
}
run "reuse_existing_hub_linked_zones" {
  command = plan
  variables { existing_zone_group = "dns" }
  assert {
    condition     = length(data.azurerm_private_dns_zone.shared) == 4 && length(azurerm_private_dns_zone.target) == 0 && length(azurerm_private_dns_zone_virtual_network_link.target) == 8 && alltrue([for k in keys(azurerm_private_dns_zone_virtual_network_link.target) : !endswith(k, "-hub")])
    error_message = "Reuse the hub's four zones and existing hub links, adding two spoke links per zone."
  }
}
run "reject_worldwide_ingress" {
  command = plan
  variables { onprem_cidr = "0.0.0.0/0" }
  expect_failures = [var.onprem_cidr]
}
run "reject_colliding_hub_addresses" {
  command = plan
  variables {
    hub = { resource_group = "hub", vnet_name = "hub", firewall_ip = "10.1.0.4", resolver_ip = "10.1.0.4", rule_group_priority = 450, firewall_policy_id = "/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/hub/providers/Microsoft.Network/firewallPolicies/hub" }
  }
  expect_failures = [var.hub]
}
