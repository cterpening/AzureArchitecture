# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

module "batch_main" {
  source  = "Azure/avm-res-batch-batchaccount/azurerm"
  version = "0.3.0"

  name                                = "batch${var.environment}"
  resource_group_name                 = azurerm_resource_group.main.name
  location                            = azurerm_resource_group.main.location
  pool_allocation_mode                = "BatchService"
  storage_account_id                  = azurerm_storage_account.main.id
  storage_account_authentication_mode = "StorageKeys"
  tags                                = local.tags
  identity                            = [{ type = "SystemAssigned" }]
  enable_telemetry                    = var.enable_avm_telemetry
}
