variable "mainframe_archive" {
  description = "Optional separate binary archive account and transfer identity. Its blobs have no automatic tiering or expiry policy."
  type = object({
    account_name = string
    principal_id = string
  })
  default = null
  validation {
    condition = var.mainframe_archive == null ? true : (
      can(regex("^[a-z0-9]{3,24}$", var.mainframe_archive.account_name)) &&
      can(regex("(?i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.mainframe_archive.principal_id))
    )
    error_message = "Supply a valid storage account name and the transfer service principal object ID."
  }
}

resource "azapi_resource" "mainframe" {
  count     = var.mainframe_archive == null ? 0 : 1
  type      = "Microsoft.Storage/storageAccounts@2023-05-01"
  parent_id = azurerm_resource_group.main.id
  name      = var.mainframe_archive.account_name
  location  = azurerm_resource_group.main.location
  tags      = local.tags
  body = jsonencode({
    kind = "StorageV2"
    sku  = { name = "Standard_GRS" }
    properties = {
      minimumTlsVersion        = "TLS1_2"
      supportsHttpsTrafficOnly = true
      allowSharedKeyAccess     = false
      allowBlobPublicAccess    = false
    }
  })
  lifecycle {
    precondition {
      condition     = var.mainframe_archive.account_name != local.storage_name
      error_message = "Use a separate account for the mainframe archive to preserve its retention boundary."
    }
  }
}

resource "azapi_resource" "mainframe_blobs" {
  count     = var.mainframe_archive == null ? 0 : 1
  type      = "Microsoft.Storage/storageAccounts/blobServices@2023-05-01"
  parent_id = azapi_resource.mainframe[0].id
  name      = "default"
  body = jsonencode({ properties = {
    isVersioningEnabled            = true
    deleteRetentionPolicy          = { enabled = true, days = 30 }
    containerDeleteRetentionPolicy = { enabled = true, days = 30 }
  } })
}

resource "azapi_resource" "mainframe_container" {
  for_each  = var.mainframe_archive == null ? toset([]) : toset(["mainframe-raw", "mainframe-records"])
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  parent_id = azapi_resource.mainframe_blobs[0].id
  name      = each.value
  body      = jsonencode({ properties = { publicAccess = "None" } })
}

resource "azurerm_role_assignment" "mainframe_transfer" {
  for_each             = azapi_resource.mainframe_container
  scope                = each.value.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.mainframe_archive.principal_id
  principal_type       = "ServicePrincipal"
}
