# Virtual Network (only created if private endpoints are enabled)
resource "azurerm_virtual_network" "main" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = local.vnet_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = [var.vnet_address_space]

  tags = local.common_tags
}

# Subnet for Private Endpoints
resource "azurerm_subnet" "private_endpoints" {
  count                = var.enable_private_endpoints ? 1 : 0
  name                 = "snet-private-endpoints"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = [cidrsubnet(var.vnet_address_space, 8, 0)]

  private_endpoint_network_policies = "Disabled"
}

# Subnet for App Service VNet Integration
resource "azurerm_subnet" "app_service" {
  count                = var.enable_private_endpoints ? 1 : 0
  name                 = "snet-app-service"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = [cidrsubnet(var.vnet_address_space, 8, 1)]

  delegation {
    name = "app-service-delegation"

    service_delegation {
      name    = "Microsoft.Web/serverFarms"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}

# Subnet for Azure OpenAI Service Endpoint
resource "azurerm_subnet" "openai" {
  count                = var.enable_private_endpoints ? 1 : 0
  name                 = "snet-openai"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = [cidrsubnet(var.vnet_address_space, 8, 2)]

  service_endpoint {
    service = "Microsoft.CognitiveServices"
  }
}

# Subnet for Cosmos DB Service Endpoint
resource "azurerm_subnet" "cosmos" {
  count                = var.enable_private_endpoints ? 1 : 0
  name                 = "snet-cosmos"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = [cidrsubnet(var.vnet_address_space, 8, 3)]

  service_endpoint {
    service = "Microsoft.AzureCosmosDB"
  }
}

# Subnet for Storage Service Endpoint
resource "azurerm_subnet" "storage" {
  count                = var.enable_private_endpoints ? 1 : 0
  name                 = "snet-storage"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = [cidrsubnet(var.vnet_address_space, 8, 4)]

  service_endpoint {
    service = "Microsoft.Storage"
  }
}

# Subnet for Key Vault Service Endpoint
resource "azurerm_subnet" "key_vault" {
  count                = var.enable_private_endpoints ? 1 : 0
  name                 = "snet-key-vault"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = [cidrsubnet(var.vnet_address_space, 8, 5)]

  service_endpoint {
    service = "Microsoft.KeyVault"
  }
}

# Network Security Group for Private Endpoints Subnet
resource "azurerm_network_security_group" "private_endpoints" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.vnet_name}-private-endpoints-nsg"
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowVnetInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "VirtualNetwork"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags
}

# Associate NSG with Private Endpoints Subnet
resource "azurerm_subnet_network_security_group_association" "private_endpoints" {
  count                     = var.enable_private_endpoints ? 1 : 0
  subnet_id                 = azurerm_subnet.private_endpoints[0].id
  network_security_group_id = azurerm_network_security_group.private_endpoints[0].id
}

# Network Security Group for App Service Subnet
resource "azurerm_network_security_group" "app_service" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.vnet_name}-app-service-nsg"
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowHTTPSInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowVnetOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "VirtualNetwork"
  }

  tags = local.common_tags
}

# Associate NSG with App Service Subnet
resource "azurerm_subnet_network_security_group_association" "app_service" {
  count                     = var.enable_private_endpoints ? 1 : 0
  subnet_id                 = azurerm_subnet.app_service[0].id
  network_security_group_id = azurerm_network_security_group.app_service[0].id
}