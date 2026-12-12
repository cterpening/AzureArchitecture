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

resource "azurerm_recovery_services_vault" "main" {
  name                         = "rsv-${local.name_prefix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  sku                          = "Standard"
  immutability                 = var.independent_copy == null ? null : (var.independent_copy.lock_after_test ? "Locked" : "Unlocked")
  cross_region_restore_enabled = true
  tags                         = merge(local.common_tags, var.tags)
}

resource "azurerm_backup_policy_vm" "main" {
  name                = "policy-vm-daily-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name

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

  depends_on = [data.azapi_resource.backup_config, azurerm_recovery_services_vault_resource_guard_association.copy]
}

resource "azurerm_backup_protected_vm" "main" {
  for_each = toset(var.vm_ids)

  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name
  source_vm_id        = each.value
  backup_policy_id    = azurerm_backup_policy_vm.main.id
}