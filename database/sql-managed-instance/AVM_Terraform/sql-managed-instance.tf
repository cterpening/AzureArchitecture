# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  tags                       = local.common_tags

  network_acls {
    default_action = "Allow"
    bypass         = "AzureServices"
  }
}

resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_address_space]
  tags                = local.common_tags
}

resource "azurerm_subnet" "sqlmi" {
  name                 = "snet-sqlmi"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.sqlmi_subnet_prefix]

  delegation {
    name = "sqlmi-delegation"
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

resource "azurerm_network_security_group" "sqlmi" {
  name                = "nsg-snet-sqlmi"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_subnet_network_security_group_association" "sqlmi" {
  subnet_id                 = azurerm_subnet.sqlmi.id
  network_security_group_id = azurerm_network_security_group.sqlmi.id
}

resource "azurerm_route_table" "sqlmi" {
  name                = "rt-sqlmi"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_subnet_route_table_association" "sqlmi" {
  subnet_id      = azurerm_subnet.sqlmi.id
  route_table_id = azurerm_route_table.sqlmi.id
}

module "instance_main" {
  source  = "Azure/avm-res-sql-managedinstance/azurerm"
  version = "0.3.3"

  depends_on = [
    azurerm_subnet_network_security_group_association.sqlmi,
    azurerm_subnet_route_table_association.sqlmi
  ]
  name                               = local.sqlmi_name
  location                           = azurerm_resource_group.main.location
  tags                               = local.common_tags
  resource_group_name                = azurerm_resource_group.main.name
  managed_identities                 = { user_assigned_resource_ids = [azurerm_user_assigned_identity.main.id] }
  advanced_threat_protection_enabled = false
  security_alert_policy              = null
  storage_account_type               = "GRS"
  zone_redundant_enabled             = false
  administrator_login                = var.sqlmi_admin_login
  administrator_login_password       = var.sqlmi_admin_password
  license_type                       = "LicenseIncluded"
  sku_name                           = var.sqlmi_sku
  storage_size_in_gb                 = var.sqlmi_storage_size_gb
  subnet_id                          = azurerm_subnet.sqlmi.id
  vcores                             = var.sqlmi_vcores
  enable_telemetry                   = false
}
