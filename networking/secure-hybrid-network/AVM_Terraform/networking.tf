# Virtual Network
resource "azurerm_virtual_network" "main" {
  name                = "vnet-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = var.vnet_address_space
  tags                = local.common_tags

  dynamic "ddos_protection_plan" {
    for_each = var.enable_ddos_protection ? [1] : []
    content {
      id     = azurerm_network_ddos_protection_plan.main[0].id
      enable = true
    }
  }
}

# DDoS Protection Plan (optional)
resource "azurerm_network_ddos_protection_plan" "main" {
  count               = var.enable_ddos_protection ? 1 : 0
  name                = "ddos-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# Gateway Subnet (for VPN Gateway)
resource "azurerm_subnet" "gateway" {
  name                 = local.subnets.gateway.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = local.subnets.gateway.address_prefixes
}

# Azure Firewall Subnet
resource "azurerm_subnet" "firewall" {
  name                 = local.subnets.firewall.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = local.subnets.firewall.address_prefixes
}

# DMZ Subnet
resource "azurerm_subnet" "dmz" {
  name                 = local.subnets.dmz.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = local.subnets.dmz.address_prefixes
}

# Internal Subnet
resource "azurerm_subnet" "internal" {
  name                 = local.subnets.internal.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = local.subnets.internal.address_prefixes
}

# Azure Bastion Subnet
resource "azurerm_subnet" "bastion" {
  count                = var.enable_bastion ? 1 : 0
  name                 = local.subnets.bastion.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = local.subnets.bastion.address_prefixes
}

# Network Security Group for DMZ Subnet
resource "azurerm_network_security_group" "dmz" {
  name                = "nsg-dmz-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  # Allow inbound from VPN Gateway
  security_rule {
    name                       = "AllowVpnGatewayInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.gateway_subnet_prefix
    destination_address_prefix = var.dmz_subnet_prefix
  }

  # Allow inbound from Azure Firewall
  security_rule {
    name                       = "AllowFirewallInbound"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.firewall_subnet_prefix
    destination_address_prefix = var.dmz_subnet_prefix
  }

  # Allow outbound to Internal Subnet
  security_rule {
    name                       = "AllowInternalOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.dmz_subnet_prefix
    destination_address_prefix = var.internal_subnet_prefix
  }

  # Allow outbound to Internet via Firewall
  security_rule {
    name                       = "AllowInternetOutbound"
    priority                   = 110
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.dmz_subnet_prefix
    destination_address_prefix = "Internet"
  }
}

# Network Security Group for Internal Subnet
resource "azurerm_network_security_group" "internal" {
  name                = "nsg-internal-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  # Allow inbound from DMZ
  security_rule {
    name                       = "AllowDmzInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.dmz_subnet_prefix
    destination_address_prefix = var.internal_subnet_prefix
  }

  # Allow inbound from VPN Gateway (on-premises)
  security_rule {
    name                       = "AllowVpnGatewayInbound"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.gateway_subnet_prefix
    destination_address_prefix = var.internal_subnet_prefix
  }

  # Allow outbound to DMZ
  security_rule {
    name                       = "AllowDmzOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.internal_subnet_prefix
    destination_address_prefix = var.dmz_subnet_prefix
  }

  # Allow outbound to Internet via Firewall
  security_rule {
    name                       = "AllowInternetOutbound"
    priority                   = 110
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.internal_subnet_prefix
    destination_address_prefix = "Internet"
  }
}

# Associate NSG with DMZ Subnet
resource "azurerm_subnet_network_security_group_association" "dmz" {
  subnet_id                 = azurerm_subnet.dmz.id
  network_security_group_id = azurerm_network_security_group.dmz.id
}

# Associate NSG with Internal Subnet
resource "azurerm_subnet_network_security_group_association" "internal" {
  subnet_id                 = azurerm_subnet.internal.id
  network_security_group_id = azurerm_network_security_group.internal.id
}

# Route Table for DMZ Subnet
resource "azurerm_route_table" "dmz" {
  name                          = "rt-dmz-${local.resource_suffix}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  bgp_route_propagation_enabled = !(false)
  tags                          = local.common_tags

  # Route internet traffic through Azure Firewall
  route {
    name                   = "InternetViaFirewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.main.ip_configuration[0].private_ip_address
  }

  # Route internal subnet traffic through Azure Firewall
  route {
    name                   = "InternalViaFirewall"
    address_prefix         = var.internal_subnet_prefix
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.main.ip_configuration[0].private_ip_address
  }
}

# Route Table for Internal Subnet
resource "azurerm_route_table" "internal" {
  name                          = "rt-internal-${local.resource_suffix}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  bgp_route_propagation_enabled = !(false)
  tags                          = local.common_tags

  # Route internet traffic through Azure Firewall
  route {
    name                   = "InternetViaFirewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.main.ip_configuration[0].private_ip_address
  }

  # Route on-premises traffic through VPN Gateway
  route {
    name           = "OnPremisesViaVpn"
    address_prefix = var.on_premises_address_space[0]
    next_hop_type  = "VirtualNetworkGateway"
  }
}

# Associate Route Table with DMZ Subnet
resource "azurerm_subnet_route_table_association" "dmz" {
  subnet_id      = azurerm_subnet.dmz.id
  route_table_id = azurerm_route_table.dmz.id
}

# Associate Route Table with Internal Subnet
resource "azurerm_subnet_route_table_association" "internal" {
  subnet_id      = azurerm_subnet.internal.id
  route_table_id = azurerm_route_table.internal.id
}
