variable "sci_storage_account_name" {
  description = "Globally unique ADLS account for the optional Software Carbon Intensity example. Omit to deploy the host alone."
  type        = string
  default     = null
  validation {
    condition     = var.sci_storage_account_name == null || can(regex("^[a-z0-9]{3,24}$", var.sci_storage_account_name))
    error_message = "Supply a storage account name of 3 to 24 lowercase letters and digits."
  }
}

resource "azurerm_storage_account" "sci" {
  count                           = var.sci_storage_account_name == null ? 0 : 1
  name                            = var.sci_storage_account_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  is_hns_enabled                  = true
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

resource "azurerm_storage_container" "sci" {
  for_each              = var.sci_storage_account_name == null ? toset([]) : toset(["measurements", "scores"])
  name                  = each.key
  storage_account_id    = azurerm_storage_account.sci[0].id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "sci" {
  for_each             = azurerm_storage_container.sci
  scope                = each.value.resource_manager_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_function_app_flex_consumption.main.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
