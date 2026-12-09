variable "enable_metadata_search" {
  description = "Provision separate Blob and Table inputs for the optional two-indexer document metadata workload."
  type        = bool
  default     = false
}

resource "azurerm_storage_container" "metadata_documents" {
  count                 = var.enable_metadata_search ? 1 : 0
  name                  = "metadata-documents"
  storage_account_name  = azurerm_storage_account.corpus.name
  container_access_type = "private"
}
resource "azurerm_storage_table" "document_metadata" {
  count                = var.enable_metadata_search ? 1 : 0
  name                 = "DocumentMetadata"
  storage_account_name = azurerm_storage_account.corpus.name
}
resource "azurerm_role_assignment" "table_reader" {
  count                = var.enable_metadata_search ? 1 : 0
  scope                = "${azurerm_storage_account.corpus.id}/tableServices/default/tables/${azurerm_storage_table.document_metadata[0].name}"
  role_definition_name = "Storage Table Data Reader"
  principal_id         = nonsensitive(module.search_main.resource.identity[0].principal_id)
}
output "metadata_settings" {
  value = var.enable_metadata_search ? {
    search_endpoint = "https://${nonsensitive(module.search_main.resource.name)}.search.windows.net"
    storage_id      = azurerm_storage_account.corpus.id
    blob_endpoint   = azurerm_storage_account.corpus.primary_blob_endpoint
    table_endpoint  = azurerm_storage_account.corpus.primary_table_endpoint
  } : null
}
