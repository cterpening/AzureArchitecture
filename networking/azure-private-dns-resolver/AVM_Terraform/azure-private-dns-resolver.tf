# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-privdns-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "inbound" {
  name                 = "snet-dns-inbound"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/28"]

  delegation {
    name = "dns-delegation"
    service_delegation {
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
      name    = "Microsoft.Network/dnsResolvers"
    }
  }
}

resource "azurerm_subnet" "outbound" {
  name                 = "snet-dns-outbound"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/28"]

  delegation {
    name = "dns-delegation"
    service_delegation {
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
      name    = "Microsoft.Network/dnsResolvers"
    }
  }
}

module "resolver_main" {
  source  = "Azure/avm-res-network-dnsresolver/azurerm"
  version = "0.9.0"

  name                        = "dnsresolver-${var.environment}"
  location                    = azurerm_resource_group.main.location
  tags                        = local.tags
  parent_id                   = azurerm_resource_group.main.id
  virtual_network_resource_id = azurerm_virtual_network.main.id
  enable_telemetry            = false
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  name                    = "dns-inbound-ep"
  private_dns_resolver_id = module.resolver_main.resource_id
  location                = azurerm_resource_group.main.location

  ip_configurations {
    private_ip_allocation_method = "Dynamic"
    subnet_id                    = azurerm_subnet.inbound.id
  }

  tags = local.tags
}
