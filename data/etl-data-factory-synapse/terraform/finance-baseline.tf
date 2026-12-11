variable "finance_baseline" {
  description = "Existing source, Key Vault, Databricks compute and Azure SQL serving database for the optional finance snapshot pipeline."
  type = object({
    sourceServer          = string
    sourceDatabase        = string
    sourceUsername        = string
    sourcePasswordSecret  = string
    keyVaultUrl           = string
    databricksUrl         = string
    databricksWorkspaceId = string
    databricksClusterId   = string
    notebookPath          = string
    servingServer         = string
    servingDatabase       = string
    cloudRuntime          = optional(string, "AutoResolveIntegrationRuntime")
  })
  default = null
  validation {
    condition     = var.finance_baseline == null ? true : alltrue([for value in values(var.finance_baseline) : try(length(trimspace(value)) > 0, false)])
    error_message = "Supply all finance integration settings, including the name of the source password secret in Key Vault."
  }
}

resource "azurerm_resource_group_template_deployment" "finance_baseline" {
  count               = var.finance_baseline == null ? 0 : 1
  name                = substr("${azurerm_data_factory.main.name}-finance", 0, 64)
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../finance-baseline/factory.json")
  parameters_content = jsonencode({
    factoryName = { value = azurerm_data_factory.main.name }
    storageName = { value = azurerm_storage_account.main.name }
    config      = { value = var.finance_baseline }
  })
  depends_on = [azurerm_storage_data_lake_gen2_filesystem.raw, azurerm_storage_data_lake_gen2_filesystem.curated]
}

resource "azurerm_role_assignment" "finance_raw_writer" {
  count                = var.finance_baseline == null ? 0 : 1
  scope                = "${azurerm_storage_account.main.id}/blobServices/default/containers/${azurerm_storage_data_lake_gen2_filesystem.raw.name}"
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_data_factory.main.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "finance_curated_reader" {
  count                = var.finance_baseline == null ? 0 : 1
  scope                = "${azurerm_storage_account.main.id}/blobServices/default/containers/${azurerm_storage_data_lake_gen2_filesystem.curated.name}"
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_data_factory.main.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
