# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_resource_group" "dr" {
  name     = local.dr_rg_name
  location = var.dr_location
  tags     = merge(local.common_tags, { Role = "DisasterRecovery" })
}

module "vault_primary" {
  source  = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"

  name                         = local.vault_primary_name
  location                     = azurerm_resource_group.primary.location
  resource_group_name          = azurerm_resource_group.primary.name
  sku                          = "Standard"
  tags                         = local.common_tags
  soft_delete_enabled          = "Enabled"
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = false
  immutability                 = null
  enable_telemetry             = var.enable_avm_telemetry
  managed_identities           = { system_assigned = true }
}

module "vault_dr" {
  source  = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"

  name                         = local.vault_dr_name
  location                     = azurerm_resource_group.dr.location
  resource_group_name          = azurerm_resource_group.dr.name
  sku                          = "Standard"
  tags                         = merge(local.common_tags, { Role = "DisasterRecovery" })
  soft_delete_enabled          = "Enabled"
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = false
  immutability                 = null
  enable_telemetry             = var.enable_avm_telemetry
  managed_identities           = { system_assigned = true }
}

resource "azurerm_backup_policy_vm" "daily" {
  name                = "bp-vm-daily-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.primary.name
  recovery_vault_name = module.vault_primary.resource.name

  backup {
    frequency = "Daily"
    time      = "23:00"
  }

  retention_daily {
    count = var.backup_retention_days
  }

  retention_weekly {
    count    = var.backup_weekly_count
    weekdays = ["Sunday"]
  }

  retention_monthly {
    count    = var.backup_monthly_count
    weekdays = ["Sunday"]
    weeks    = ["Last"]
  }
}

resource "azurerm_site_recovery_fabric" "primary" {
  name                = "fabric-primary-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.dr.name
  recovery_vault_name = module.vault_dr.resource.name
  location            = local.location
}

resource "azurerm_site_recovery_fabric" "dr" {
  name                = "fabric-dr-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.dr.name
  recovery_vault_name = module.vault_dr.resource.name
  location            = var.dr_location

  depends_on = [azurerm_site_recovery_fabric.primary]
}

resource "azurerm_site_recovery_protection_container" "primary" {
  name                 = "container-primary-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.dr.name
  recovery_vault_name  = module.vault_dr.resource.name
  recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
}

resource "azurerm_site_recovery_protection_container" "dr" {
  name                 = "container-dr-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.dr.name
  recovery_vault_name  = module.vault_dr.resource.name
  recovery_fabric_name = azurerm_site_recovery_fabric.dr.name
}
