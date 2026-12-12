# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = merge(local.common_tags, var.tags)
}

module "vault_main" {
  source  = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"

  name                         = "rsv-${local.name_prefix}"
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  sku                          = "Standard"
  tags                         = merge(local.common_tags, var.tags)
  soft_delete_enabled          = "Enabled"
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = true
  immutability                 = var.independent_copy == null ? null : (var.independent_copy.lock_after_test ? "Locked" : "Unlocked")
  enable_telemetry             = var.enable_avm_telemetry
}

resource "azurerm_backup_policy_vm" "main" {
  name                = "policy-vm-daily-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = module.vault_main.resource.name

  depends_on = [azurerm_recovery_services_vault_resource_guard_association.copy]

  timezone = var.backup_timezone

  backup {
    frequency = "Daily"
    time      = "02:00"
  }

  retention_daily {
    count = var.retention_daily_count
  }

  retention_weekly {
    count    = var.retention_weekly_count
    weekdays = ["Sunday"]
  }

  retention_monthly {
    count    = var.retention_monthly_count
    weekdays = ["Sunday"]
    weeks    = ["First"]
  }
}

resource "azurerm_backup_protected_vm" "main" {
  for_each = toset(var.vm_ids)

  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = module.vault_main.resource.name
  source_vm_id        = each.value
  backup_policy_id    = azurerm_backup_policy_vm.main.id
}
