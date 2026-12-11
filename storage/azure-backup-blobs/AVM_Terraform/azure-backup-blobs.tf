# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                     = "stbackupblob${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags

  blob_properties {
    versioning_enabled  = true
    change_feed_enabled = true
  }
}

module "backup_main" {
  source  = "Azure/avm-res-dataprotection-backupvault/azurerm"
  version = "1.2.0"

  name                = "bvault-blobs-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
  datastore_type      = "VaultStore"
  redundancy          = "LocallyRedundant"
  managed_identities  = { system_assigned = true }
  soft_delete         = "On"
}

resource "azurerm_data_protection_backup_policy_blob_storage" "main" {
  name                                   = "bkpol-blobs-${var.environment}"
  vault_id                               = module.backup_main.resource_id
  operational_default_retention_duration = "P30D"
}
