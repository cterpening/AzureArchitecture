###############################################################################
# VNet + Subnets
###############################################################################
resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = [var.vnet_address_space]
  tags                = local.tags
}

# AzureBastionSubnet â€” name is mandatory, min /26
resource "azurerm_subnet" "bastion" {
  name                 = local.bastion_subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.bastion_subnet_prefix]
}

# VM workload subnet
resource "azurerm_network_security_group" "vm" {
  name                = local.vm_nsg_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  security_rule {
    name                       = "deny-inbound-internet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet" "vm" {
  name                 = local.vm_subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.vm_subnet_prefix]
}

resource "azurerm_subnet_network_security_group_association" "vm" {
  subnet_id                 = azurerm_subnet.vm.id
  network_security_group_id = azurerm_network_security_group.vm.id
}

###############################################################################
# Public IP for Bastion (not needed for Developer SKU but included for Basic+)
###############################################################################
resource "azurerm_public_ip" "bastion" {
  name                = local.bastion_pip_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

###############################################################################
# Azure Bastion
###############################################################################
module "bastion_main" {
  source  = "Azure/avm-res-network-bastionhost/azurerm"
  version = "0.10.0"

  name      = local.bastion_name
  location  = azurerm_resource_group.main.location
  tags      = local.tags
  parent_id = azurerm_resource_group.main.id
  zones     = []
  ip_configuration = {
    name                 = "ipconfig"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion.id
    create_public_ip     = false
  }
  sku              = var.bastion_sku
  enable_telemetry = false
}
