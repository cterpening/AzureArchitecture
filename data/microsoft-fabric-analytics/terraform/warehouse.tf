resource "azapi_resource" "warehouse_landing" {
  count     = try(local.product.warehouse_ingest, false) ? 1 : 0
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  name      = "warehouse-ingest"
  parent_id = "${azapi_resource.product[0].id}/blobServices/default"
  body      = { properties = { publicAccess = "None" } }
}

resource "azurerm_role_assignment" "warehouse_source_reader" {
  count                = length(azapi_resource.warehouse_landing)
  scope                = azapi_resource.warehouse_landing[0].id
  principal_id         = local.product.identity_principal_id
  principal_type       = "ServicePrincipal"
  role_definition_name = "Storage Blob Data Reader"
}

resource "azurerm_role_assignment" "warehouse_source_publisher" {
  count                = length(azapi_resource.warehouse_landing)
  scope                = azapi_resource.warehouse_landing[0].id
  principal_id         = local.product.producer_group_id
  principal_type       = "Group"
  role_definition_name = "Storage Blob Data Contributor"
}

output "warehouse_contract" {
  description = "Workspace identity and dedicated ADLS source used by the Fabric Warehouse load."
  value = length(azapi_resource.warehouse_landing) == 0 ? null : {
    workspaceId         = local.product.workspace_id
    identityPrincipalId = local.product.identity_principal_id
    sourceRoot          = "https://${local.product.storage_account_name}.dfs.core.windows.net/warehouse-ingest"
  }
}
