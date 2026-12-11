terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "resource_group_name" {
  description = "Existing resource group in which to create the provider circuit and connection."
  type        = string
}
variable "circuit_name" { type = string }
variable "log_analytics_workspace_id" {
  description = "Existing Log Analytics workspace for route-change logs and circuit metrics."
  type        = string
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({
    Environment        = "dev"
    Workload           = "expressroute-private-peering"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
}
variable "service_provider_name" { type = string }
variable "peering_location" {
  description = "Carrier peering site from the carrier offering."
  type        = string
}
variable "bandwidth_mbps" {
  type = number
  validation {
    condition     = var.bandwidth_mbps > 0 && var.bandwidth_mbps == floor(var.bandwidth_mbps)
    error_message = "Supply a positive integer bandwidth supported by the carrier."
  }
}

variable "private_peering" {
  description = "Set after the carrier provisions the circuit. The gateway and circuit must share a subscription."
  type = object({
    gateway_resource_group = string
    gateway_name           = string
    interface_cidr         = string
    vlan_id                = number
    customer_asn           = number
  })
  default = null
  validation {
    condition = var.private_peering == null ? true : (
      try(cidrnetmask(var.private_peering.interface_cidr) == "255.255.255.248" &&
      "${cidrhost(var.private_peering.interface_cidr, 0)}/29" == var.private_peering.interface_cidr, false) &&
      var.private_peering.vlan_id >= 1 && var.private_peering.vlan_id <= 4094 &&
      var.private_peering.vlan_id == floor(var.private_peering.vlan_id) &&
      var.private_peering.customer_asn >= 1 && var.private_peering.customer_asn < 4294967295 &&
      var.private_peering.customer_asn == floor(var.private_peering.customer_asn) && var.private_peering.customer_asn != 12076
    )
    error_message = "Supply a canonical IPv4 /29, a VLAN of 1–4094 and a valid customer ASN distinct from Microsoft AS12076."
  }
}

data "azurerm_resource_group" "circuit" {
  name = var.resource_group_name
}

resource "azurerm_express_route_circuit" "main" {
  name                  = var.circuit_name
  resource_group_name   = data.azurerm_resource_group.circuit.name
  location              = data.azurerm_resource_group.circuit.location
  service_provider_name = var.service_provider_name
  peering_location      = var.peering_location
  bandwidth_in_mbps     = var.bandwidth_mbps
  tags                  = local.tags
  sku {
    tier   = "Standard"
    family = "MeteredData"
  }
}

data "azurerm_virtual_network_gateway" "existing" {
  count               = var.private_peering == null ? 0 : 1
  name                = var.private_peering.gateway_name
  resource_group_name = var.private_peering.gateway_resource_group
}

resource "azurerm_express_route_circuit_peering" "private" {
  count                         = var.private_peering == null ? 0 : 1
  peering_type                  = "AzurePrivatePeering"
  express_route_circuit_name    = azurerm_express_route_circuit.main.name
  resource_group_name           = data.azurerm_resource_group.circuit.name
  peer_asn                      = var.private_peering.customer_asn
  vlan_id                       = var.private_peering.vlan_id
  primary_peer_address_prefix   = cidrsubnet(var.private_peering.interface_cidr, 1, 0)
  secondary_peer_address_prefix = cidrsubnet(var.private_peering.interface_cidr, 1, 1)
  ipv4_enabled                  = true

  lifecycle {
    precondition {
      condition     = azurerm_express_route_circuit.main.service_provider_provisioning_state == "Provisioned"
      error_message = "Wait for the service provider to provision this circuit before configuring BGP peering."
    }
  }
}

resource "azurerm_virtual_network_gateway_connection" "private" {
  count                      = var.private_peering == null ? 0 : 1
  name                       = "conn-${var.circuit_name}"
  resource_group_name        = data.azurerm_resource_group.circuit.name
  location                   = data.azurerm_virtual_network_gateway.existing[0].location
  type                       = "ExpressRoute"
  virtual_network_gateway_id = data.azurerm_virtual_network_gateway.existing[0].id
  express_route_circuit_id   = azurerm_express_route_circuit.main.id
  depends_on                 = [azurerm_express_route_circuit_peering.private]
  tags                       = local.tags

  lifecycle {
    precondition {
      condition     = data.azurerm_virtual_network_gateway.existing[0].type == "ExpressRoute"
      error_message = "Select the ExpressRoute virtual network gateway for the Azure VNet."
    }
  }
}

resource "azurerm_monitor_diagnostic_setting" "circuit" {
  name                       = "circuit-routing"
  target_resource_id         = azurerm_express_route_circuit.main.id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_log { category = "PeeringRouteLog" }
  enabled_metric { category = "AllMetrics" }
}

output "circuit_name" { value = azurerm_express_route_circuit.main.name }
