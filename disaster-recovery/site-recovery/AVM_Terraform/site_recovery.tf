# Azure Site Recovery — Primary + DR Recovery Services Vaults

# Primary resource group
resource "azurerm_resource_group" "dr" {
  name     = local.dr_resource_group_name
  location = var.dr_location
  tags     = local.tags
}

# Primary Recovery Services Vault
module "vault_primary" {
  source  = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"

  name                         = local.vault_name
  location                     = azurerm_resource_group.this.location
  resource_group_name          = azurerm_resource_group.this.name
  sku                          = "Standard"
  tags                         = local.tags
  soft_delete_enabled          = "Enabled"
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = false
  immutability                 = null
  enable_telemetry             = var.enable_avm_telemetry
  managed_identities           = { system_assigned = true }
}

# DR (secondary region) Recovery Services Vault
module "vault_dr" {
  source  = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"

  name                         = local.dr_vault_name
  location                     = azurerm_resource_group.dr.location
  resource_group_name          = azurerm_resource_group.dr.name
  sku                          = "Standard"
  tags                         = local.tags
  soft_delete_enabled          = "Enabled"
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = false
  immutability                 = null
  enable_telemetry             = var.enable_avm_telemetry
  managed_identities           = { system_assigned = true }
}
