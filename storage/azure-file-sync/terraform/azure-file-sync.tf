# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                            = "stfilesync${var.environment}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags

  dynamic "network_rules" {
    for_each = var.private_network == null ? [] : [1]
    content {
      default_action = local.restrict_public_access ? "Deny" : "Allow"
      bypass         = ["AzureServices"]
    }
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_share" "main" {
  name               = "share-sync"
  storage_account_id = azurerm_storage_account.main.id
  quota              = 50
}

resource "azurerm_storage_sync" "main" {
  name                    = "storagesync-${var.environment}"
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  incoming_traffic_policy = local.restrict_public_access ? "AllowVirtualNetworksOnly" : "AllowAllTraffic"
  tags                    = local.tags
}

resource "azurerm_storage_sync_group" "main" {
  name            = "sync-group-main"
  storage_sync_id = azurerm_storage_sync.main.id
}

resource "azurerm_storage_sync_cloud_endpoint" "main" {
  name                  = "cloud-endpoint"
  storage_sync_group_id = azurerm_storage_sync_group.main.id
  file_share_name       = azurerm_storage_share.main.name
  storage_account_id    = azurerm_storage_account.main.id
}
