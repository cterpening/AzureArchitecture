module "storage_main" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.11.0"

  name                     = local.storage_name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "GRS"
  account_kind             = "StorageV2"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
  parent_id                = azurerm_resource_group.main.id
  blob_properties = {
    versioning_enabled = true
    change_feed = {
      enabled = true
    }
    delete_retention_policy = {
      days    = 30
      enabled = true
    }
  }
  network_rules = {
    default_action = "Allow"
    bypass         = ["AzureServices"]
  }
  account_sku_name                 = null
  public_network_access_enabled    = true
  shared_access_key_enabled        = true
  allow_nested_items_to_be_public  = true
  local_user_enabled               = true
  cross_tenant_replication_enabled = false
  enable_telemetry                 = var.enable_avm_telemetry
}

resource "azurerm_storage_management_policy" "main" {
  storage_account_id = module.storage_main.resource_id

  rule {
    name    = "tier-to-cool-after-30-days"
    enabled = true

    filters {
      blob_types = ["blockBlob"]
    }

    actions {
      base_blob {
        tier_to_cool_after_days_since_modification_greater_than    = 30
        tier_to_archive_after_days_since_modification_greater_than = 90
        delete_after_days_since_modification_greater_than          = 365
      }

      snapshot {
        delete_after_days_since_creation_greater_than = 30
      }

      version {
        delete_after_days_since_creation = 90
      }
    }
  }

  rule {
    name    = "delete-old-logs"
    enabled = true

    filters {
      blob_types   = ["blockBlob"]
      prefix_match = ["logs/"]
    }

    actions {
      base_blob {
        delete_after_days_since_modification_greater_than = 180
      }
    }
  }
}
