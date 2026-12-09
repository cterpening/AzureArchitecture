module "storage_main" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.11.0"

  name                            = local.storage_account_name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = var.storage_replication_type
  account_kind                    = "StorageV2"
  access_tier                     = var.storage_access_tier
  is_hns_enabled                  = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = true
  tags                            = local.common_tags
  parent_id                       = azurerm_resource_group.main.id
  account_sku_name                = "Standard_${var.storage_replication_type}"
  public_network_access_enabled   = true
  network_rules                   = null
  blob_properties = {
    versioning_enabled = false
    delete_retention_policy = {
      days    = 7
      enabled = true
    }
    container_delete_retention_policy = {
      days    = 7
      enabled = true
    }
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_storage_container" "zones" {
  for_each              = toset(var.container_names)
  name                  = each.value
  storage_account_name  = module.storage_main.name
  container_access_type = "private"
}
