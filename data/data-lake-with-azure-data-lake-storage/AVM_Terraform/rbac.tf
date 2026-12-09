resource "azurerm_role_assignment" "current_user_storage_blob_data_owner" {
  count                = var.assign_current_user_storage_blob_data_owner ? 1 : 0
  scope                = module.storage_main.resource_id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = data.azurerm_client_config.current.object_id
}
