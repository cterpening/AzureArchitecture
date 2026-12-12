resource "azurerm_virtual_network_peering" "perimeter" {
  name                      = "to-${local.e.name}-perimeter"
  resource_group_name       = local.e.hub_resource_group
  virtual_network_name      = local.e.hub_vnet_name
  remote_virtual_network_id = local.e.perimeter_vnet_id
  allow_forwarded_traffic   = true
  allow_gateway_transit     = false
  use_remote_gateways       = false
}
resource "azurerm_firewall_policy_rule_collection_group" "sap" {
  name               = "${local.e.name}-sap"
  firewall_policy_id = local.e.firewall_policy_id
  priority           = local.e.rule_group_priority
  nat_rule_collection {
    name     = "sap-support"
    priority = 100
    action   = "Dnat"
    rule {
      name                = "support-snc"
      protocols           = ["TCP"]
      source_addresses    = local.e.vendor_networks
      destination_address = local.e.firewall_public_ip
      destination_ports   = ["3299"]
      translated_address  = local.e.router_ip
      translated_port     = "3299"
    }
  }
  network_rule_collection {
    name     = "private-and-snc"
    priority = 200
    action   = "Allow"
    rule {
      name                  = "router-to-support"
      protocols             = ["TCP"]
      source_addresses      = [local.e.router_ip]
      destination_addresses = local.e.vendor_networks
      destination_ports     = ["3299"]
    }
    rule {
      name                  = "router-to-sap"
      protocols             = ["TCP"]
      source_addresses      = [local.e.router_ip]
      destination_addresses = local.e.sap_app_ips
      destination_ports     = ["3200"]
    }
    rule {
      name                  = "connector-to-sap"
      protocols             = ["TCP"]
      source_addresses      = [local.e.connector_ip]
      destination_addresses = local.e.sap_app_ips
      destination_ports     = ["44300"]
    }
  }
  application_rule_collection {
    name     = "btp"
    priority = 300
    action   = "Allow"
    rule {
      name              = "connector-tunnel"
      source_addresses  = [local.e.connector_ip]
      destination_fqdns = local.e.btp_hosts
      protocols {
        type = "Https"
        port = 443
      }
    }
  }
}
