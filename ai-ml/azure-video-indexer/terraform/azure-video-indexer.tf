# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "media" {
  count                           = var.existing_storage_account_id == null ? 1 : 0
  name                            = "stvi${substr(sha256(lower(azurerm_resource_group.main.id)), 0, 20)}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

locals {
  media_storage_id = var.existing_storage_account_id != null ? var.existing_storage_account_id : azurerm_storage_account.media[0].id
}

resource "azurerm_resource_group_template_deployment" "video_indexer" {
  name                = "video-indexer-deployment"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  parameters_content = jsonencode({
    storageAccountId = { value = local.media_storage_id }
    accountName      = { value = local.video_indexer_name }
  })

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = { storageAccountId = { type = "string" }, accountName = { type = "string" } }
    resources = [
      {
        type       = "Microsoft.VideoIndexer/accounts"
        apiVersion = "2024-01-01"
        name       = "[parameters('accountName')]"
        location   = local.location
        identity = {
          type = "SystemAssigned"
        }
        properties = {
          storageServices = { resourceId = "[parameters('storageAccountId')]" }
        }
        tags = local.tags
      }
    ]
    outputs = {
      principalId = {
        type  = "string"
        value = "[reference(resourceId('Microsoft.VideoIndexer/accounts', parameters('accountName')), '2024-01-01', 'Full').identity.principalId]"
      }
    }
  })
}

resource "azurerm_role_assignment" "media" {
  scope                            = local.media_storage_id
  role_definition_name             = "Storage Blob Data Contributor"
  principal_id                     = jsondecode(azurerm_resource_group_template_deployment.video_indexer.output_content).principalId.value
  skip_service_principal_aad_check = true
}
