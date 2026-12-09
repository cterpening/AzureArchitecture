# Resource Group for Hub-Spoke Topology
resource "azurerm_resource_group" "network" {
  name     = var.resource_group_name
  location = local.location
  tags     = var.tags
}