# Virtual Network
resource "azurerm_virtual_network" "main" {
  count = var.enable_vnet_integration ? 1 : 0

  name                = local.vnet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  address_space       = var.vnet_address_space

  tags = local.common_tags
}

# Batch Pool Subnet
resource "azurerm_subnet" "batch" {
  count = var.enable_vnet_integration ? 1 : 0

  name                 = local.batch_subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = [var.batch_subnet_prefix]

  service_endpoint {
    service = "Microsoft.Storage"
  }

  service_endpoint {
    service = "Microsoft.KeyVault"
  }

  dynamic "service_endpoint" {
    for_each = var.enable_container_registry ? ["Microsoft.ContainerRegistry"] : []
    content { service = service_endpoint.value }
  }

  delegation {
    name = "batch-delegation"

    service_delegation {
      name = "Microsoft.Batch/batchAccounts"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action"
      ]
    }
  }
}

# Network Security Group for Batch Subnet
resource "azurerm_network_security_group" "batch" {
  count = var.enable_vnet_integration ? 1 : 0

  name                = local.nsg_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location

  # Allow outbound to Storage
  security_rule {
    name                       = "AllowStorageOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "Storage"
  }

  # Allow outbound to Batch Service
  security_rule {
    name                       = "AllowBatchOutbound"
    priority                   = 110
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "BatchNodeManagement"
  }

  # Allow outbound to Key Vault
  security_rule {
    name                       = "AllowKeyVaultOutbound"
    priority                   = 120
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "AzureKeyVault"
  }

  # Allow inbound from Batch Service
  security_rule {
    name                       = "AllowBatchInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["29876", "29877"]
    source_address_prefix      = "BatchNodeManagement"
    destination_address_prefix = "VirtualNetwork"
  }

  tags = local.common_tags
}

# Associate NSG with Batch Subnet
resource "azurerm_subnet_network_security_group_association" "batch" {
  count = var.enable_vnet_integration ? 1 : 0

  subnet_id                 = azurerm_subnet.batch[0].id
  network_security_group_id = azurerm_network_security_group.batch[0].id
}