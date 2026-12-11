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

resource "azurerm_recovery_services_vault" "primary" {
  name                = local.vault_primary_name
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  sku                 = "Standard"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_recovery_services_vault" "dr" {
  name                = local.vault_dr_name
  resource_group_name = azurerm_resource_group.dr.name
  location            = azurerm_resource_group.dr.location
  sku                 = "Standard"
  tags                = merge(local.common_tags, { Role = "DisasterRecovery" })

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_backup_policy_vm" "daily" {
  name                = "bp-vm-daily-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.primary.name
  recovery_vault_name = azurerm_recovery_services_vault.primary.name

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

  depends_on = [data.azapi_resource.backup_config["primary"]]
}

resource "azurerm_site_recovery_fabric" "primary" {
  name                = "fabric-primary-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.dr.name
  recovery_vault_name = azurerm_recovery_services_vault.dr.name
  location            = local.location

  depends_on = [data.azapi_resource.backup_config["dr"]]
}

resource "azurerm_site_recovery_fabric" "dr" {
  name                = "fabric-dr-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.dr.name
  recovery_vault_name = azurerm_recovery_services_vault.dr.name
  location            = var.dr_location

  depends_on = [azurerm_site_recovery_fabric.primary]
}

resource "azurerm_site_recovery_protection_container" "primary" {
  name                 = "container-primary-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.dr.name
  recovery_vault_name  = azurerm_recovery_services_vault.dr.name
  recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
}

resource "azurerm_site_recovery_protection_container" "dr" {
  name                 = "container-dr-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.dr.name
  recovery_vault_name  = azurerm_recovery_services_vault.dr.name
  recovery_fabric_name = azurerm_site_recovery_fabric.dr.name
}