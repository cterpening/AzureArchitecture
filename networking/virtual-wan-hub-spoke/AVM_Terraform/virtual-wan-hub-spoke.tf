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

module "wan" {
  source  = "Azure/avm-ptn-alz-connectivity-virtual-wan/azurerm"
  version = "0.18.2"

  enable_telemetry = false
  location         = azurerm_resource_group.main.location
  tags             = local.common_tags
  virtual_wan_settings = {
    enabled_resources = { ddos_protection_plan = false }
    virtual_wan = {
      name                = "vwan-${var.project_name}-${local.resource_suffix}"
      location            = azurerm_resource_group.main.location
      resource_group_name = azurerm_resource_group.main.name
      type                = "Standard"
      tags                = local.common_tags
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
        name           = "vhub-${var.project_name}-${local.resource_suffix}"
        parent_id      = azurerm_resource_group.main.id
        address_prefix = var.hub_address_prefix
        sku            = "Standard"
        tags           = local.common_tags
      }
    }
  }
}



resource "azurerm_virtual_network" "workload_a" {
  name                = "vnet-${var.project_name}-workloada-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke_a_cidr]
  tags                = local.common_tags
}

resource "azurerm_virtual_network" "workload_b" {
  name                = "vnet-${var.project_name}-workloadb-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke_b_cidr]
  tags                = local.common_tags
}

resource "azurerm_virtual_hub_connection" "workload_a" {
  name                      = "conn-workloada"
  virtual_hub_id            = module.wan.virtual_hub_resource_ids["primary"]
  remote_virtual_network_id = azurerm_virtual_network.workload_a.id

  routing {
    associated_route_table_id = format("%s/hubRouteTables/defaultRouteTable", module.wan.virtual_hub_resource_ids["primary"])
    propagated_route_table {
      route_table_ids = [format("%s/hubRouteTables/defaultRouteTable", module.wan.virtual_hub_resource_ids["primary"])]
      labels          = ["default"]
    }
  }
}

resource "azurerm_virtual_hub_connection" "workload_b" {
  name                      = "conn-workloadb"
  virtual_hub_id            = module.wan.virtual_hub_resource_ids["primary"]
  remote_virtual_network_id = azurerm_virtual_network.workload_b.id

  routing {
    associated_route_table_id = format("%s/hubRouteTables/defaultRouteTable", module.wan.virtual_hub_resource_ids["primary"])
    propagated_route_table {
      route_table_ids = [format("%s/hubRouteTables/defaultRouteTable", module.wan.virtual_hub_resource_ids["primary"])]
      labels          = ["default"]
    }
  }
}

resource "azurerm_public_ip" "firewall" {
  count               = var.deploy_firewall ? 1 : 0
  name                = "pip-fw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_firewall" "hub" {
  count               = var.deploy_firewall ? 1 : 0
  name                = "afw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "AZFW_Hub"
  sku_tier            = "Standard"
  virtual_hub {
    virtual_hub_id  = module.wan.virtual_hub_resource_ids["primary"]
    public_ip_count = 1
  }
  tags = local.common_tags
}