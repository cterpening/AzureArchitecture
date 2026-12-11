locals {
  recovery_archive = try(local.product.recovery_archive, null)
}

resource "azapi_resource" "checkpoints" {
  count     = local.recovery_archive == null ? 0 : 1
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  name      = "recovery-checkpoints"
  parent_id = "${azapi_resource.product[0].id}/blobServices/default"
  body      = { properties = { publicAccess = "None" } }
}

resource "azapi_resource" "checkpoint_retention" {
  count     = length(azapi_resource.checkpoints)
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers/immutabilityPolicies@2023-05-01"
  name      = "default"
  parent_id = azapi_resource.checkpoints[0].id
  body      = { properties = { immutabilityPeriodSinceCreationInDays = local.recovery_archive.retention_days } }
}

resource "azurerm_role_assignment" "checkpoint_writer" {
  count                = length(azapi_resource.checkpoints)
  scope                = azapi_resource.checkpoints[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = local.recovery_archive.writer_object_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "checkpoint_reader" {
  count                = length(azapi_resource.checkpoints)
  scope                = azapi_resource.checkpoints[0].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = local.recovery_archive.reader_object_id
  principal_type       = "ServicePrincipal"
}

output "recovery_contract" {
  description = "Secondary region, target Fabric workspace and isolated checkpoint container."
  value = local.recovery_archive == null ? null : {
    region              = var.location
    workspaceId         = local.product.workspace_id
    identityPrincipalId = local.product.identity_principal_id
    archiveUrl          = "https://${local.product.storage_account_name}.blob.core.windows.net/recovery-checkpoints"
  }
}
