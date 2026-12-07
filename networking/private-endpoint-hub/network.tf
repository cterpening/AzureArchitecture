# ---------------------------------------------------------------------------
# Hub Virtual Network
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network" "hub" {
  name                = local.hub_vnet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.hub_vnet_address_space]
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Private Endpoints Subnet (policy disabled for PE support)
# ---------------------------------------------------------------------------

resource "azurerm_subnet" "private_endpoints" {
  name                 = local.pe_subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.pe_subnet_prefix]

  private_endpoint_network_policies_enabled = false
}

# ---------------------------------------------------------------------------
# DNS Resolver Inbound Subnet
# ---------------------------------------------------------------------------

resource "azurerm_subnet" "dns_inbound" {
  count                = var.enable_dns_resolver ? 1 : 0
  name                 = "snet-dns-inbound"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.dns_inbound_subnet_prefix]

  delegation {
    name = "Microsoft.Network.dnsResolvers"
    service_delegation {
      name = "Microsoft.Network/dnsResolvers"
    }
  }
}

# ---------------------------------------------------------------------------
# DNS Resolver Outbound Subnet
# ---------------------------------------------------------------------------

resource "azurerm_subnet" "dns_outbound" {
  count                = var.enable_dns_resolver ? 1 : 0
  name                 = "snet-dns-outbound"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.dns_outbound_subnet_prefix]

  delegation {
    name = "Microsoft.Network.dnsResolvers"
    service_delegation {
      name = "Microsoft.Network/dnsResolvers"
    }
  }
}

# ---------------------------------------------------------------------------
# Network Security Group for Private Endpoints subnet
# ---------------------------------------------------------------------------

resource "azurerm_network_security_group" "pe" {
  name                = "nsg-${local.pe_subnet_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_subnet_network_security_group_association" "pe" {
  subnet_id                 = azurerm_subnet.private_endpoints.id
  network_security_group_id = azurerm_network_security_group.pe.id
}

resource "azurerm_monitor_diagnostic_setting" "nsg_pe" {
  count = var.enable_monitoring ? 1 : 0

  name                       = "diag-nsg-pe-${var.project_name}-${local.environment}"
  target_resource_id         = azurerm_network_security_group.pe.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}

# ---------------------------------------------------------------------------
# Hub-to-Spoke VNet Peerings
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  count                     = length(var.spoke_vnet_ids)
  name                      = "peer-hub-to-spoke-${count.index}"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.hub.name
  remote_virtual_network_id = var.spoke_vnet_ids[count.index]
  allow_forwarded_traffic   = true
  allow_gateway_transit     = false
  use_remote_gateways       = false
}


moved {
  from = azurerm_monitor_diagnostic_setting.nsg_pe
  to   = azurerm_monitor_diagnostic_setting.nsg_pe[0]
}
