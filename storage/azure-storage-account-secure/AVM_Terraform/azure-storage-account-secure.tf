# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "storage_main" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.11.0"

  name                            = "stsecure${var.environment}"
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "GRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  tags                            = local.tags
  parent_id                       = azurerm_resource_group.main.id
  blob_properties = {
    versioning_enabled = true
    change_feed = {
      enabled = true
    }
    delete_retention_policy = {
      days    = 30
      enabled = true
    }
    container_delete_retention_policy = {
      days    = 30
      enabled = true
    }
  }
  network_rules = {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }
  account_sku_name                 = null
  public_network_access_enabled    = true
  local_user_enabled               = true
  cross_tenant_replication_enabled = false
  managed_identities = {
    system_assigned = true
  }
  enable_telemetry = var.enable_avm_telemetry
}
