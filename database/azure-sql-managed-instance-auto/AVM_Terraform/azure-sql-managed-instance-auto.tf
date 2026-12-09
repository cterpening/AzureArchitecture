# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-sqlmi-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.20.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "mi" {
  name                 = "snet-mi"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.20.1.0/24"]

  delegation {
    name = "mi-delegation"
    service_delegation {
      name = "Microsoft.Sql/managedInstances"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/join/action",
        "Microsoft.Network/virtualNetworks/subnets/prepareNetworkPolicies/action",
        "Microsoft.Network/virtualNetworks/subnets/unprepareNetworkPolicies/action",
      ]
    }
  }
}

resource "azurerm_network_security_group" "mi" {
  name                = "nsg-sqlmi-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

resource "azurerm_subnet_network_security_group_association" "mi" {
  subnet_id                 = azurerm_subnet.mi.id
  network_security_group_id = azurerm_network_security_group.mi.id
}

resource "azurerm_route_table" "mi" {
  name                = "rt-sqlmi-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

resource "azurerm_subnet_route_table_association" "mi" {
  subnet_id      = azurerm_subnet.mi.id
  route_table_id = azurerm_route_table.mi.id
}

module "instance_primary" {
  source  = "Azure/avm-res-sql-managedinstance/azurerm"
  version = "0.3.3"

  name                               = "sqlmi-primary-${var.environment}"
  location                           = azurerm_resource_group.main.location
  tags                               = local.tags
  resource_group_name                = azurerm_resource_group.main.name
  managed_identities                 = { system_assigned = true }
  advanced_threat_protection_enabled = false
  security_alert_policy              = null
  storage_account_type               = "GRS"
  zone_redundant_enabled             = false
  administrator_login                = "sqladmin"
  administrator_login_password       = var.admin_password
  license_type                       = "BasePrice"
  sku_name                           = "GP_Gen5"
  storage_size_in_gb                 = 32
  subnet_id                          = azurerm_subnet.mi.id
  vcores                             = 4
  enable_telemetry                   = false
}
