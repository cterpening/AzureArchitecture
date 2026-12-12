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

variable "spokes_per_hub" {
  type    = number
  default = 2
  validation {
    condition     = var.spokes_per_hub >= 1 && var.spokes_per_hub <= 495 && floor(var.spokes_per_hub) == var.spokes_per_hub
    error_message = "Use 1–495 workload spokes per hub. One further connection belongs to its inspection VNet."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  tags = merge({ Environment = "dev", Workload = "massive-scale-workloads", ManagedBy = "Terraform", Owner = "platform-team", CostCenter = "unassigned", DataClassification = "Internal" }, var.tags)
  hubs = { for i in range(4) : "hub${i + 1}" => {
    region    = var.regions[floor(i / 2)]
    aggregate = cidrsubnet("10.0.0.0/14", 2, i)
  } }
  spokes = merge([for k, h in local.hubs : { for j in range(var.spokes_per_hub) : "${k}-${format("%03d", j + 1)}" => { region = h.region, prefix = cidrsubnet(h.aggregate, 9, j) } }]...)
}

resource "azurerm_resource_group" "workloads" {
  name     = "rg-${var.name}-workloads"
  location = var.regions[0]
  tags     = local.tags
}

resource "azurerm_virtual_network" "workload" {
  for_each            = local.spokes
  name                = "vnet-${var.name}-${each.key}"
  location            = each.value.region
  resource_group_name = azurerm_resource_group.workloads.name
  address_space       = [each.value.prefix]
  tags                = local.tags
}

resource "azurerm_subnet" "workload" {
  for_each             = local.spokes
  name                 = "workloads"
  virtual_network_name = azurerm_virtual_network.workload[each.key].name
  resource_group_name  = azurerm_resource_group.workloads.name
  address_prefixes     = [cidrsubnet(each.value.prefix, 1, 0)]
}

output "spoke_ids" { value = { for k, v in azurerm_virtual_network.workload : k => v.id } }
