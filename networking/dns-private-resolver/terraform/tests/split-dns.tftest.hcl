mock_provider "azurerm" {
  mock_resource "azurerm_private_dns_zone" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateDnsZones/orders.example.org" }
  }
}
mock_provider "random" {}
variables {
  project_name    = "dns"
  resource_suffix = "demo"
}

run "existing_resolver_without_dns_records" {
  command = plan
  assert {
    condition     = length(azurerm_dns_cname_record.public_app) == 0 && length(azurerm_private_dns_zone.private_app) == 0 && length(azurerm_private_dns_zone.hybrid) == 0 && length(azurerm_private_dns_resolver_virtual_network_link.workload) == 0
    error_message = "The default resolver must leave the public namespace and private overrides alone."
  }
}
run "two_views_one_hostname" {
  command = plan
  variables {
    split_dns = {
      public_zone_name           = "example.org"
      public_zone_resource_group = "rg-public-dns"
      record_label               = "orders"
      front_door_hostname        = "edge-123.z01.azurefd.net"
      gateway_private_ipv4       = "172.20.10.8"
    }
  }
  assert {
    condition = (
      azurerm_dns_cname_record.public_app["app"].zone_name == "example.org" &&
      azurerm_dns_cname_record.public_app["app"].resource_group_name == "rg-public-dns" &&
      azurerm_dns_cname_record.public_app["app"].name == "orders" &&
      azurerm_dns_cname_record.public_app["app"].record == "edge-123.z01.azurefd.net" &&
      azurerm_private_dns_zone.private_app["app"].name == "orders.example.org" &&
      azurerm_private_dns_a_record.private_app["app"].private_dns_zone_id == azurerm_private_dns_zone.private_app["app"].id &&
      azurerm_private_dns_zone_virtual_network_link.resolver["app"].private_dns_zone_id == azurerm_private_dns_zone.private_app["app"].id &&
      azurerm_private_dns_a_record.private_app["app"].name == "@" &&
      contains(azurerm_private_dns_a_record.private_app["app"].records, "172.20.10.8") &&
      !azurerm_private_dns_zone_virtual_network_link.resolver["app"].registration_enabled
    )
    error_message = "The public host must alias Front Door and the private view must return only the gateway address."
  }
}
run "reject_public_gateway_address" {
  command = plan
  variables {
    split_dns = {
      public_zone_name           = "example.org"
      public_zone_resource_group = "rg-public-dns"
      record_label               = "orders"
      front_door_hostname        = "edge.azurefd.net"
      gateway_private_ipv4       = "172.32.0.1"
    }
  }
  expect_failures = [var.split_dns]
}

run "workload_and_resolver_forward_both_namespaces" {
  command = plan
  variables {
    forwarding_domain       = "corp.example."
    on_premises_dns_servers = ["192.168.10.8", "192.168.10.9"]
    hybrid_dns = {
      zone_name        = "az.example"
      record_name      = "db"
      ipv4_address     = "10.20.2.4"
      workload_vnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/apps/providers/Microsoft.Network/virtualNetworks/workload"
    }
  }
  override_resource {
    target          = azurerm_private_dns_zone.hybrid["hybrid"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateDnsZones/az.example" }
  }
  override_resource {
    target          = azurerm_virtual_network.main
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/hub" }
  }
  override_resource {
    target          = azurerm_private_dns_resolver_dns_forwarding_ruleset.main
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/dnsForwardingRulesets/outbound" }
  }
  assert {
    condition = (
      azurerm_private_dns_zone.hybrid["hybrid"].name == var.hybrid_dns.zone_name &&
      azurerm_private_dns_a_record.hybrid["hybrid"].name == var.hybrid_dns.record_name &&
      toset(azurerm_private_dns_a_record.hybrid["hybrid"].records) == toset([var.hybrid_dns.ipv4_address]) &&
      azurerm_private_dns_a_record.hybrid["hybrid"].private_dns_zone_id == azurerm_private_dns_zone.hybrid["hybrid"].id &&
      azurerm_private_dns_zone_virtual_network_link.hybrid_resolver["hybrid"].virtual_network_id == azurerm_virtual_network.main.id &&
      azurerm_private_dns_zone_virtual_network_link.hybrid_workload["hybrid"].virtual_network_id == var.hybrid_dns.workload_vnet_id &&
      alltrue([for link in [azurerm_private_dns_zone_virtual_network_link.hybrid_resolver["hybrid"], azurerm_private_dns_zone_virtual_network_link.hybrid_workload["hybrid"]] : link.private_dns_zone_id == azurerm_private_dns_zone.hybrid["hybrid"].id && !link.registration_enabled]) &&
      azurerm_private_dns_resolver_virtual_network_link.workload["hybrid"].virtual_network_id == var.hybrid_dns.workload_vnet_id &&
      azurerm_private_dns_resolver_virtual_network_link.workload["hybrid"].dns_forwarding_ruleset_id == azurerm_private_dns_resolver_forwarding_rule.onprem.dns_forwarding_ruleset_id &&
      azurerm_private_dns_resolver_forwarding_rule.onprem.domain_name == var.forwarding_domain &&
      azurerm_private_dns_resolver_forwarding_rule.onprem.enabled &&
      toset([for target in azurerm_private_dns_resolver_forwarding_rule.onprem.target_dns_servers : target.ip_address if target.port == 53]) == toset(var.on_premises_dns_servers)
    )
    error_message = "Both VNets must resolve the Azure A record and the workload must forward the on-premises zone through the hub."
  }
}
