# Storage Account for Function App
resource "azurerm_storage_account" "function" {
  name                            = local.storage_account_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = var.storage_account_tier
  account_replication_type        = var.storage_account_replication_type
  allow_nested_items_to_be_public = true
  min_tls_version                 = "TLS1_2"

  tags = local.common_tags
}

# Storage Container for checkpoints
resource "azurerm_storage_container" "checkpoints" {
  name                  = "eventhub-checkpoints"
  storage_account_id    = azurerm_storage_account.function.id
  container_access_type = "private"
}