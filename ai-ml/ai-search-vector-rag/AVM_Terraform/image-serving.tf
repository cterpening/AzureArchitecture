variable "image_serving" {
  description = "Enable managed document image ingestion using a same-subscription Foundry account with a multimodal chat and embedding deployment."
  type = object({
    foundry_name           = string
    foundry_resource_group = string
    reader_principal_id    = string
  })
  default = null
  validation {
    condition = var.image_serving == null ? true : (
      can(regex("^[A-Za-z0-9-]+$", var.image_serving.foundry_name)) &&
      length(var.image_serving.foundry_resource_group) > 0 &&
      can(regex("^[a-fA-F0-9]{8}-([a-fA-F0-9]{4}-){3}[a-fA-F0-9]{12}$", var.image_serving.reader_principal_id))
    )
    error_message = "Supply a Foundry account name, resource group and reader principal object UUID."
  }
}

locals {
  image_enabled    = var.image_serving != null
  asset_name       = "stfig${substr(var.project_name, 0, 10)}${substr(local.resource_suffix, 0, 8)}"
  image_foundry_id = local.image_enabled ? "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${var.image_serving.foundry_resource_group}/providers/Microsoft.CognitiveServices/accounts/${var.image_serving.foundry_name}" : ""
}

resource "azurerm_storage_account" "image_assets" {
  count                           = local.image_enabled ? 1 : 0
  name                            = local.asset_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.common_tags
}

resource "azurerm_storage_container" "image_assets" {
  count                 = local.image_enabled ? 1 : 0
  name                  = "image-assets"
  storage_account_name  = azurerm_storage_account.image_assets[0].name
  container_access_type = "private"
}

locals {
  image_grants = local.image_enabled ? {
    write     = { scope = azurerm_storage_account.image_assets[0].id, role = "Storage Blob Data Contributor", principal = nonsensitive(module.search_main.resource.identity[0].principal_id) }
    extract   = { scope = local.image_foundry_id, role = "Cognitive Services User", principal = nonsensitive(module.search_main.resource.identity[0].principal_id) }
    inference = { scope = local.image_foundry_id, role = "Cognitive Services OpenAI User", principal = nonsensitive(module.search_main.resource.identity[0].principal_id) }
    read      = { scope = azurerm_storage_account.image_assets[0].id, role = "Storage Blob Data Reader", principal = var.image_serving.reader_principal_id }
    query     = { scope = module.search_main.resource_id, role = "Search Index Data Reader", principal = var.image_serving.reader_principal_id }
  } : {}
}
resource "azurerm_role_assignment" "image" {
  for_each             = local.image_grants
  scope                = each.value.scope
  role_definition_name = each.value.role
  principal_id         = each.value.principal
}

output "image_settings" {
  value = local.image_enabled ? {
    search_endpoint   = "https://${nonsensitive(module.search_main.resource.name)}.search.windows.net"
    foundry_endpoint  = "https://${var.image_serving.foundry_name}.services.ai.azure.com"
    source_storage_id = azurerm_storage_account.corpus.id
    asset_storage_id  = azurerm_storage_account.image_assets[0].id
    asset_endpoint    = azurerm_storage_account.image_assets[0].primary_blob_endpoint
  } : null
}
