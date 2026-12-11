variable "edge_models" {
  description = "Optional model account and Entra object IDs for the edge host reader and model publisher."
  type        = object({ account_name = string, reader_id = string, publisher_id = string })
  default     = null
}

resource "azurerm_storage_account" "models" {
  count                           = var.edge_models == null ? 0 : 1
  name                            = var.edge_models.account_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

resource "azurerm_storage_container" "models" {
  count                 = var.edge_models == null ? 0 : 1
  name                  = "edge-models"
  storage_account_id    = azurerm_storage_account.models[0].id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "model_reader" {
  count                = var.edge_models == null ? 0 : 1
  scope                = azurerm_storage_container.models[0].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = var.edge_models.reader_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "model_publisher" {
  count                = var.edge_models == null ? 0 : 1
  scope                = azurerm_storage_container.models[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.edge_models.publisher_id
  principal_type       = "ServicePrincipal"
}
