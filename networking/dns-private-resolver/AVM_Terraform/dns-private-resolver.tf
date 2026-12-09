# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "inbound" {
  name                 = "snet-dns-inbound"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/28"]

  delegation {
    name = "Microsoft.Network.dnsResolvers"
    service_delegation {
      name    = "Microsoft.Network/dnsResolvers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

resource "azurerm_subnet" "outbound" {
  name                 = "snet-dns-outbound"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/28"]

  delegation {
    name = "Microsoft.Network.dnsResolvers"
    service_delegation {
      name    = "Microsoft.Network/dnsResolvers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

module "resolver_main" {
  source  = "Azure/avm-res-network-dnsresolver/azurerm"
  version = "0.9.0"

  name                        = local.resolver_name
  location                    = azurerm_resource_group.main.location
  tags                        = local.common_tags
  parent_id                   = azurerm_resource_group.main.id
  virtual_network_resource_id = azurerm_virtual_network.main.id
  enable_telemetry            = false
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  name                    = "inbound-ep"
  private_dns_resolver_id = module.resolver_main.resource_id
  location                = azurerm_resource_group.main.location
  tags                    = local.common_tags

  ip_configurations {
    private_ip_allocation_method = "Dynamic"
    subnet_id                    = azurerm_subnet.inbound.id
  }
}

resource "azurerm_private_dns_resolver_outbound_endpoint" "main" {
  name                    = "outbound-ep"
  private_dns_resolver_id = module.resolver_main.resource_id
  location                = azurerm_resource_group.main.location
  subnet_id               = azurerm_subnet.outbound.id
  tags                    = local.common_tags
}

resource "azurerm_private_dns_resolver_dns_forwarding_ruleset" "main" {
  name                                       = "fwdruleset-${local.resource_suffix}"
  resource_group_name                        = azurerm_resource_group.main.name
  location                                   = azurerm_resource_group.main.location
  private_dns_resolver_outbound_endpoint_ids = [azurerm_private_dns_resolver_outbound_endpoint.main.id]
  tags                                       = local.common_tags
}

resource "azurerm_private_dns_resolver_forwarding_rule" "onprem" {
  name                      = "rule-onprem-domain"
  dns_forwarding_ruleset_id = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id
  domain_name               = var.forwarding_domain
  enabled                   = true

  dynamic "target_dns_servers" {
    for_each = var.on_premises_dns_servers
    content {
      ip_address = target_dns_servers.value
      port       = 53
    }
  }
}

resource "azurerm_private_dns_resolver_virtual_network_link" "hub" {
  name                      = "vnetlink-hub"
  dns_forwarding_ruleset_id = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id
  virtual_network_id        = azurerm_virtual_network.main.id
  metadata                  = { purpose = "hub" }
}
