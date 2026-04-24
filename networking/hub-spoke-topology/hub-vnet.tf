# Hub Virtual Network and Subnets
resource "azurerm_virtual_network" "hub" {
  name                = var.hub_vnet_name
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  address_space       = [var.hub_address_space]
  tags                = var.tags
}

# Gateway Subnet (required for VPN/ExpressRoute Gateway)
resource "azurerm_subnet" "gateway" {
  name                 = local.subnet_names.gateway
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.gateway_subnet_prefix]
}

# Azure Firewall Subnet (conditionally created)
resource "azurerm_subnet" "firewall" {
  count                = var.enable_firewall ? 1 : 0
  name                 = local.subnet_names.firewall
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.azure_firewall_subnet_prefix]
}

# Azure Bastion Subnet
resource "azurerm_subnet" "bastion" {
  name                 = local.subnet_names.bastion
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.azure_bastion_subnet_prefix]
}

# Shared Services Subnet
resource "azurerm_subnet" "shared_services" {
  name                 = "shared-services"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.shared_services_subnet_prefix]
}

# Network Security Group for Shared Services
resource "azurerm_network_security_group" "hub_shared_services" {
  name                = local.naming.hub_nsg_shared_services
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  tags                = var.tags
}

# Associate NSG with Shared Services Subnet
resource "azurerm_subnet_network_security_group_association" "hub_shared_services" {
  subnet_id                 = azurerm_subnet.shared_services.id
  network_security_group_id = azurerm_network_security_group.hub_shared_services.id
}