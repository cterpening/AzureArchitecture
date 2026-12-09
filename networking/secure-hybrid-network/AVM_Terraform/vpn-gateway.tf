# Public IP for VPN Gateway
resource "azurerm_public_ip" "vpn_gateway" {
  name                = local.vpn_pip_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.common_tags
}

# Public IP for VPN Gateway (Active-Active)
resource "azurerm_public_ip" "vpn_gateway_secondary" {
  count               = var.enable_active_active_vpn ? 1 : 0
  name                = "${local.vpn_pip_name}-secondary"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.common_tags
}

# VPN Gateway
resource "azurerm_virtual_network_gateway" "vpn" {
  name                = local.vpn_gateway_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  type                = "Vpn"
  vpn_type            = "RouteBased"
  active_active       = var.enable_active_active_vpn
  enable_bgp          = var.enable_bgp
  sku                 = var.vpn_gateway_sku
  generation          = var.vpn_gateway_generation
  tags                = local.common_tags

  lifecycle {
    precondition {
      condition     = var.vpn_gateway_sku != "VpnGw1AZ" || var.vpn_gateway_generation == "Generation1"
      error_message = "VpnGw1AZ requires Generation1. Use VpnGw2AZ or VpnGw3AZ for Generation2."
    }
  }

  ip_configuration {
    name                          = "vnetGatewayConfig"
    public_ip_address_id          = azurerm_public_ip.vpn_gateway.id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.gateway.id
  }

  dynamic "ip_configuration" {
    for_each = var.enable_active_active_vpn ? [1] : []
    content {
      name                          = "vnetGatewayConfig2"
      public_ip_address_id          = azurerm_public_ip.vpn_gateway_secondary[0].id
      private_ip_address_allocation = "Dynamic"
      subnet_id                     = azurerm_subnet.gateway.id
    }
  }

  dynamic "bgp_settings" {
    for_each = var.enable_bgp ? [1] : []
    content {
      asn = var.bgp_asn
    }
  }
}

# Local Network Gateway (represents on-premises)
resource "azurerm_local_network_gateway" "onpremises" {
  name                = "lng-onprem-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  gateway_address     = var.on_premises_gateway_ip
  address_space       = var.on_premises_address_space
  tags                = local.common_tags
}

# VPN Connection
resource "azurerm_virtual_network_gateway_connection" "onpremises" {
  name                = "vpn-connection-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  type                = "IPsec"

  virtual_network_gateway_id = azurerm_virtual_network_gateway.vpn.id
  local_network_gateway_id   = azurerm_local_network_gateway.onpremises.id

  shared_key = var.vpn_shared_key

  tags = local.common_tags

  # IPsec/IKE Policy
  ipsec_policy {
    dh_group         = "DHGroup2"
    ike_encryption   = "AES256"
    ike_integrity    = "SHA256"
    ipsec_encryption = "AES256"
    ipsec_integrity  = "SHA256"
    pfs_group        = "PFS2"
    sa_datasize      = 102400000
    sa_lifetime      = 27000
  }
}
