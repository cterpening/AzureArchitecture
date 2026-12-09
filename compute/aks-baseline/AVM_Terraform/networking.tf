# Virtual Network and Subnets for AKS
# Virtual Network
resource "azurerm_virtual_network" "aks" {
  name                = local.naming.vnet
  location            = azurerm_resource_group.aks.location
  resource_group_name = azurerm_resource_group.aks.name
  address_space       = var.vnet_address_space
  tags                = var.tags
}

# System Node Subnet
resource "azurerm_subnet" "system_nodes" {
  name                 = local.subnet_names.system_nodes
  resource_group_name  = azurerm_resource_group.aks.name
  virtual_network_name = azurerm_virtual_network.aks.name
  address_prefixes     = [var.system_node_subnet_address_prefix]
}

# User Node Subnet
resource "azurerm_subnet" "user_nodes" {
  name                 = local.subnet_names.user_nodes
  resource_group_name  = azurerm_resource_group.aks.name
  virtual_network_name = azurerm_virtual_network.aks.name
  address_prefixes     = [var.user_node_subnet_address_prefix]
}

# Pod Subnet (for Azure CNI with dynamic pod IP allocation)
resource "azurerm_subnet" "pods" {
  name                 = local.subnet_names.pods
  resource_group_name  = azurerm_resource_group.aks.name
  virtual_network_name = azurerm_virtual_network.aks.name
  address_prefixes     = [var.pod_subnet_address_prefix]

  delegation {
    name = "aks-delegation"
    service_delegation {
      name    = "Microsoft.ContainerService/managedClusters"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}
