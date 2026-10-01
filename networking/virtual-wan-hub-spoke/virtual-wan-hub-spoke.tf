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

resource "azurerm_virtual_wan" "main" {
  name                           = "vwan-${var.project_name}-${local.resource_suffix}"
  resource_group_name            = azurerm_resource_group.main.name
  location                       = azurerm_resource_group.main.location
  type                           = "Standard"
  allow_branch_to_branch_traffic = true
  tags                           = local.common_tags
}

resource "azurerm_virtual_hub" "primary" {
  name                = "vhub-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_wan_id      = azurerm_virtual_wan.main.id
  address_prefix      = var.hub_address_prefix
  sku                 = "Standard"
  tags                = local.common_tags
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
  virtual_hub_id            = azurerm_virtual_hub.primary.id
  remote_virtual_network_id = azurerm_virtual_network.workload_a.id

  routing {
    associated_route_table_id = azurerm_virtual_hub.primary.default_route_table_id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.primary.default_route_table_id]
      labels          = ["default"]
    }
  }
}

resource "azurerm_virtual_hub_connection" "workload_b" {
  name                      = "conn-workloadb"
  virtual_hub_id            = azurerm_virtual_hub.primary.id
  remote_virtual_network_id = azurerm_virtual_network.workload_b.id

  routing {
    associated_route_table_id = azurerm_virtual_hub.primary.default_route_table_id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.primary.default_route_table_id]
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
    virtual_hub_id  = azurerm_virtual_hub.primary.id
    public_ip_count = 1
  }
  tags = local.common_tags
}