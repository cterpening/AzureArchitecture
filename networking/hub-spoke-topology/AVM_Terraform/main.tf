terraform {
  # The VNet module's optional IPAM validation relies on short-circuit evaluation.
  required_version = ">= 1.12, < 2.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
  }
}

provider "azurerm" {
  features {}
}

provider "azapi" {}

locals {
  spokes_by_name = { for spoke in var.spokes : spoke.name => spoke }
}

# Resource Group for Hub-Spoke Topology
resource "azurerm_resource_group" "network" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
  lifecycle {
    precondition {
      condition     = var.spoke_connection == null || (length(local.participants) == 2 && (!local.inspect_traffic || var.enable_firewall))
      error_message = "Both named spokes must exist and firewall mode requires enable_firewall."
    }
  }
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-hub-spoke-topology"
  resource_group_name = azurerm_resource_group.network.name
  location            = azurerm_resource_group.network.location
  tags                = var.tags
}

# Management Lock for Resource Group
resource "azurerm_management_lock" "resource_group" {
  count      = var.enable_resource_lock ? 1 : 0
  name       = "lock-network-topology"
  scope      = azurerm_resource_group.network.id
  lock_level = "CanNotDelete"
  notes      = "Protects hub-spoke networking resources from accidental deletion."

  # Apply the lock after the network and diagnostics so destroy removes it first.
  depends_on = [
    azurerm_virtual_network_peering.spoke_to_hub,
    azurerm_monitor_diagnostic_setting.hub,
    azurerm_monitor_diagnostic_setting.main,
    azurerm_user_assigned_identity.main,
  ]
}
