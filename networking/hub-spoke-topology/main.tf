# Hub-Spoke Network Topology
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and computed variables
# - resource-group.tf: Resource group definition
# - hub-vnet.tf: Hub virtual network and subnets
# - firewall.tf: Azure Firewall resources
# - spokes.tf: Spoke virtual networks and associated resources
# - peering.tf: VNet peering between hub and spokes
# - management-lock.tf: Resource locks
# - variables.tf: Input variables
# - outputs.tf: Output values

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 5.16.0"
    }
  }
}

provider "azurerm" {
  features {}
}
resource "azurerm_user_assigned_identity" "main" {
  name                = "id-hub-spoke-topology"
  resource_group_name = azurerm_resource_group.network.name
  location            = azurerm_resource_group.network.location
  tags                = var.tags
}
