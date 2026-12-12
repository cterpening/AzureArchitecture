terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}


variable "name" {
  type    = string
  default = "largewan"
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,10}$", var.name))
    error_message = "Choose a lowercase alphanumeric prefix of 3–11 characters."
  }
}
variable "regions" {
  type = list(string)
  validation {
    condition     = length(var.regions) == 2 && length(distinct([for r in var.regions : lower(r)])) == 2
    error_message = "Choose two different Azure regions supporting Virtual WAN and the requested zonal VM size."
  }
}
variable "workload_subscription_id" { type = string }
variable "ssh_public_key" { type = string }
variable "spokes_per_hub" {
  type    = number
  default = 2
  validation {
    condition     = var.spokes_per_hub >= 1 && var.spokes_per_hub <= 495 && floor(var.spokes_per_hub) == var.spokes_per_hub
    error_message = "Use 1–495 workload spokes per hub. One further connection belongs to its inspection VNet."
  }
}
variable "circuit_peerings" {
  description = "Four geographically diverse pairs of same-connectivity-subscription AzurePrivatePeering IDs in hub1 to hub4 order. Each circuit belongs to exactly one hub."
  type        = list(object({ primary = string, backup = string }))
  validation {
    condition     = length(var.circuit_peerings) == 4 && length(distinct(flatten([for p in var.circuit_peerings : [lower(p.primary), lower(p.backup)]]))) == 8 && alltrue(flatten([for p in var.circuit_peerings : [for id in [p.primary, p.backup] : can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft.Network/expressRouteCircuits/[^/]+/peerings/AzurePrivatePeering$", id))]]))
    error_message = "Provide eight different ExpressRoute private peering IDs, two per hub."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({ Environment = "dev", Workload = "massive-scale-wan", ManagedBy = "Terraform", Owner = "platform-team", CostCenter = "unassigned", DataClassification = "Internal" }, var.tags)
  hubs = { for i in range(4) : "hub${i + 1}" => {
    index     = i, region = var.regions[floor(i / 2)], prefix = cidrsubnet("10.64.0.0/16", 7, i)
    aggregate = cidrsubnet("10.0.0.0/14", 2, i), security = cidrsubnet("10.65.0.0/16", 8, i), frontend = cidrhost(cidrsubnet("10.65.0.0/16", 8, i), 4)
  } }
  spokes   = merge([for k, h in local.hubs : { for j in range(var.spokes_per_hub) : "${k}-${format("%03d", j + 1)}" => { hub = k, region = h.region, prefix = cidrsubnet(h.aggregate, 9, j) } }]...)
  circuits = merge([for k, h in local.hubs : { for role, id in var.circuit_peerings[h.index] : "${k}-${role}" => { hub = k, id = id, weight = role == "primary" ? 200 : 100 } }]...)
}
resource "azurerm_resource_group" "network" {
  name     = "rg-${var.name}-connectivity"
  location = var.regions[0]
  tags     = local.tags
}
resource "azurerm_virtual_wan" "wan" {
  name                = "wan-${var.name}"
  location            = var.regions[0]
  resource_group_name = azurerm_resource_group.network.name
  type                = "Standard"
  tags                = local.tags
}
resource "azurerm_virtual_hub" "hubs" {
  for_each                               = local.hubs
  name                                   = "${var.name}-${each.key}"
  location                               = each.value.region
  resource_group_name                    = azurerm_resource_group.network.name
  virtual_wan_id                         = azurerm_virtual_wan.wan.id
  address_prefix                         = each.value.prefix
  sku                                    = "Standard"
  virtual_router_auto_scale_min_capacity = 2
  hub_routing_preference                 = "ExpressRoute"
  tags                                   = local.tags
}
resource "azurerm_express_route_gateway" "hubs" {
  for_each            = local.hubs
  name                = "er-${var.name}-${each.key}"
  location            = each.value.region
  resource_group_name = azurerm_resource_group.network.name
  virtual_hub_id      = azurerm_virtual_hub.hubs[each.key].id
  scale_units         = 2
  tags                = local.tags
}
resource "azurerm_virtual_hub_route_table" "workload" {
  for_each       = local.hubs
  name           = "workload"
  virtual_hub_id = azurerm_virtual_hub.hubs[each.key].id
  labels         = ["AllWorkloadSpokes"]
}
resource "azurerm_virtual_hub_route_table" "security" {
  for_each       = local.hubs
  name           = "security"
  virtual_hub_id = azurerm_virtual_hub.hubs[each.key].id
  labels         = ["AllSecuritySpokes", "${each.key}SecuritySpokes"]
}
resource "azurerm_virtual_hub_connection" "security" {
  for_each                  = local.hubs
  name                      = "to-security"
  virtual_hub_id            = azurerm_virtual_hub.hubs[each.key].id
  remote_virtual_network_id = azurerm_virtual_network.security[each.key].id
  internet_security_enabled = false
  routing {
    associated_route_table_id                   = azurerm_virtual_hub_route_table.security[each.key].id
    static_vnet_propagate_static_routes_enabled = false
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.hubs[each.key].default_route_table_id]
      labels          = ["AllWorkloadSpokes", "${each.key}SecuritySpokes"]
    }
    static_vnet_route {
      name                = "to-inspection"
      address_prefixes    = ["0.0.0.0/0", "172.16.0.0/16", each.value.aggregate]
      next_hop_ip_address = each.value.frontend
    }
  }
  depends_on = [azurerm_linux_virtual_machine_scale_set.inspection]
}
resource "azurerm_virtual_hub_route_table_route" "from_office" {
  for_each          = local.hubs
  route_table_id    = azurerm_virtual_hub.hubs[each.key].default_route_table_id
  name              = "local-workloads-via-inspection"
  destinations_type = "CIDR"
  destinations      = [each.value.aggregate]
  next_hop_type     = "ResourceId"
  next_hop          = azurerm_virtual_hub_connection.security[each.key].id
}
resource "azurerm_virtual_hub_route_table_route" "from_workload" {
  for_each          = local.hubs
  route_table_id    = azurerm_virtual_hub_route_table.workload[each.key].id
  name              = "branch-and-internet-via-inspection"
  destinations_type = "CIDR"
  destinations      = ["0.0.0.0/0", "172.16.0.0/16"]
  next_hop_type     = "ResourceId"
  next_hop          = azurerm_virtual_hub_connection.security[each.key].id
}
resource "azurerm_express_route_connection" "circuits" {
  for_each                         = local.circuits
  name                             = each.key
  express_route_gateway_id         = azurerm_express_route_gateway.hubs[each.value.hub].id
  express_route_circuit_peering_id = each.value.id
  routing_weight                   = each.value.weight
  internet_security_enabled        = false
  routing {
    associated_route_table_id = azurerm_virtual_hub.hubs[each.value.hub].default_route_table_id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.hubs[each.value.hub].default_route_table_id, azurerm_virtual_hub_route_table.security[each.value.hub].id]
      labels          = []
    }
  }
  depends_on = [azurerm_virtual_hub_route_table_route.from_office]
}
resource "azurerm_virtual_hub_connection" "workload" {
  for_each                  = local.spokes
  name                      = "to-${each.key}"
  virtual_hub_id            = azurerm_virtual_hub.hubs[each.value.hub].id
  remote_virtual_network_id = "/subscriptions/${var.workload_subscription_id}/resourceGroups/rg-${var.name}-workloads/providers/Microsoft.Network/virtualNetworks/vnet-${var.name}-${each.key}"
  internet_security_enabled = true
  routing {
    associated_route_table_id = azurerm_virtual_hub_route_table.workload[each.value.hub].id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub_route_table.security[each.value.hub].id]
      labels          = ["AllWorkloadSpokes", "AllSecuritySpokes"]
    }
  }
  depends_on = [azurerm_virtual_hub_route_table_route.from_workload]
}
resource "azurerm_log_analytics_workspace" "network" {
  name                = "log-${var.name}-wan"
  location            = var.regions[0]
  resource_group_name = azurerm_resource_group.network.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
output "inspection_addresses" { value = { for k, h in local.hubs : k => h.frontend } }
output "spokes_per_hub" { value = var.spokes_per_hub }
