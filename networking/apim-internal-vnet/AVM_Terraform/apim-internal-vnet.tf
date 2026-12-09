# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "apim" {
  name                 = "snet-apim"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

module "apim_main" {
  source  = "Azure/avm-res-apimanagement-service/azurerm"
  version = "0.10.0"

  name                      = "apim-${var.workload}-${var.environment}"
  location                  = azurerm_resource_group.main.location
  tags                      = local.tags
  resource_group_name       = azurerm_resource_group.main.name
  managed_identities        = { system_assigned = true }
  virtual_network_subnet_id = azurerm_subnet.apim.id
  publisher_email           = "platform@example.com"
  publisher_name            = "Platform Team"
  sku_name                  = "Developer_1"
  virtual_network_type      = "Internal"
  enable_telemetry          = false
}
