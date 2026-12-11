# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_data_protection_backup_vault" "main" {
  name                = "bvault-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  datastore_type      = "VaultStore"
  redundancy          = "GeoRedundant"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_data_protection_backup_policy_blob_storage" "main" {
  name                                   = "bkpol-blobs-${var.environment}"
  vault_id                               = azurerm_data_protection_backup_vault.main.id
  operational_default_retention_duration = "P30D"
}
