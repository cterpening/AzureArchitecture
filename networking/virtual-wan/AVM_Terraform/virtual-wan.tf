# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = merge(local.common_tags, var.tags)
}

module "wan" {
  source  = "Azure/avm-ptn-alz-connectivity-virtual-wan/azurerm"
  version = "0.18.2"

  enable_telemetry = false
  location         = azurerm_resource_group.main.location
  tags             = merge(local.common_tags, var.tags)
  virtual_wan_settings = {
    enabled_resources = { ddos_protection_plan = false }
    virtual_wan = {
      name                = "vwan-${local.name_prefix}"
      location            = azurerm_resource_group.main.location
      resource_group_name = azurerm_resource_group.main.name
      type                = "Standard"
      tags                = merge(local.common_tags, var.tags)
    }
  }
  virtual_hubs = {
    primary = {
      is_primary        = true
      location          = azurerm_resource_group.main.location
      default_parent_id = azurerm_resource_group.main.id
      enabled_resources = {
        firewall                              = false
        firewall_policy                       = false
        bastion                               = false
        virtual_network_gateway_express_route = false
        virtual_network_gateway_vpn           = false
        private_dns_zones                     = false
        private_dns_resolver                  = false
        sidecar_virtual_network               = false
      }
      hub = {
        name           = "vhub-${local.name_prefix}"
        parent_id      = azurerm_resource_group.main.id
        address_prefix = var.hub_address_prefix
        sku            = "Standard"
        tags           = merge(local.common_tags, var.tags)
      }
    }
  }
}



resource "azurerm_vpn_gateway" "main" {
  name                = "vpngw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_hub_id      = module.wan.virtual_hub_resource_ids["primary"]
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_express_route_gateway" "main" {
  count               = var.enable_expressroute_gateway ? 1 : 0
  name                = "ergw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_hub_id      = module.wan.virtual_hub_resource_ids["primary"]
  scale_units         = 1
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_network" "spoke1" {
  name                = "vnet-spoke1-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke1_address_space]
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_network" "spoke2" {
  name                = "vnet-spoke2-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke2_address_space]
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_hub_connection" "spoke1" {
  name                      = "conn-spoke1"
  virtual_hub_id            = module.wan.virtual_hub_resource_ids["primary"]
  remote_virtual_network_id = azurerm_virtual_network.spoke1.id
}

resource "azurerm_virtual_hub_connection" "spoke2" {
  name                      = "conn-spoke2"
  virtual_hub_id            = module.wan.virtual_hub_resource_ids["primary"]
  remote_virtual_network_id = azurerm_virtual_network.spoke2.id
}