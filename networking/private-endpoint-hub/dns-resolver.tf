# ---------------------------------------------------------------------------
# Azure DNS Private Resolver (optional)
# Enables custom DNS forwarding from on-premises to Azure private DNS
# ---------------------------------------------------------------------------

resource "azurerm_private_dns_resolver" "main" {
  count               = var.enable_dns_resolver ? 1 : 0
  name                = local.dns_resolver_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_network_id  = azurerm_virtual_network.hub.id
  tags                = local.common_tags
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  count                   = var.enable_dns_resolver ? 1 : 0
  name                    = "inbound-endpoint"
  private_dns_resolver_id = azurerm_private_dns_resolver.main[0].id
  location                = azurerm_resource_group.main.location
  tags                    = local.common_tags

  ip_configurations {
    private_ip_allocation_method = "Dynamic"
    subnet_id                    = azurerm_subnet.dns_inbound[0].id
  }
}

resource "azurerm_private_dns_resolver_outbound_endpoint" "main" {
  count                   = var.enable_dns_resolver ? 1 : 0
  name                    = "outbound-endpoint"
  private_dns_resolver_id = azurerm_private_dns_resolver.main[0].id
  location                = azurerm_resource_group.main.location
  subnet_id               = azurerm_subnet.dns_outbound[0].id
  tags                    = local.common_tags
}
