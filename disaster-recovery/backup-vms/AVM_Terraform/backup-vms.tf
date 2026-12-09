# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "vault_main" {
  source  = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"

  name                         = "rsv-${var.workload}-${var.environment}"
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  sku                          = "Standard"
  tags                         = local.tags
  soft_delete_enabled          = "Enabled"
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = false
  immutability                 = null
  enable_telemetry             = var.enable_avm_telemetry
  managed_identities           = { system_assigned = true }
}

resource "azurerm_backup_policy_vm" "daily" {
  name                = "bkpol-vm-daily-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = module.vault_main.resource.name

  backup {
    frequency = "Daily"
    time      = "02:00"
  }

  retention_daily {
    count = 30
  }

  retention_weekly {
    count    = 12
    weekdays = ["Sunday"]
  }

  retention_monthly {
    count    = 12
    weekdays = ["Sunday"]
    weeks    = ["First"]
  }
}
