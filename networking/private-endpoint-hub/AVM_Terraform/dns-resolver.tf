# ---------------------------------------------------------------------------
# Azure DNS Private Resolver (optional)
# Enables custom DNS forwarding from on-premises to Azure private DNS
# ---------------------------------------------------------------------------

module "resolver_main" {
  source  = "Azure/avm-res-network-dnsresolver/azurerm"
  version = "0.9.0"

  count                       = var.enable_dns_resolver ? 1 : 0
  name                        = local.dns_resolver_name
  location                    = azurerm_resource_group.main.location
  tags                        = local.common_tags
  parent_id                   = azurerm_resource_group.main.id
  virtual_network_resource_id = azurerm_virtual_network.hub.id
  enable_telemetry            = false
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  count                   = var.enable_dns_resolver ? 1 : 0
  name                    = "inbound-endpoint"
  private_dns_resolver_id = module.resolver_main[0].resource_id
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
  private_dns_resolver_id = module.resolver_main[0].resource_id
  location                = azurerm_resource_group.main.location
  subnet_id               = azurerm_subnet.dns_outbound[0].id
  tags                    = local.common_tags
}
