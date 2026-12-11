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
    condition     = length(azurerm_dns_cname_record.public_app) == 0 && length(azurerm_private_dns_zone.private_app) == 0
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
