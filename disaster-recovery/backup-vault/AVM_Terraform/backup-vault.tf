# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "backup_main" {
  source  = "Azure/avm-res-dataprotection-backupvault/azurerm"
  version = "1.2.0"

  name                = "bvault-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
  datastore_type      = "VaultStore"
  redundancy          = "GeoRedundant"
  managed_identities  = { system_assigned = true }
  soft_delete         = "On"
}

resource "azurerm_data_protection_backup_policy_blob_storage" "main" {
  name                                   = "bkpol-blobs-${var.environment}"
  vault_id                               = module.backup_main.resource_id
  operational_default_retention_duration = "P30D"
}
