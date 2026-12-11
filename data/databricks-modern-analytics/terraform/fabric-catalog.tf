variable "fabric_catalog" {
  description = "Existing Fabric workspace, ADLS connection principal, Unity Catalog and Fabric cloud connections for a selected SMB reporting table."
  type = object({
    workspace_id             = string
    storage_reader_object_id = string
    databricks_connection_id = string
    storage_connection_id    = string
    catalog_name             = string
  })
  default = null
  validation {
    condition = var.fabric_catalog == null ? true : (
      can(regex("^[a-z][a-z0-9_]{1,62}$", var.fabric_catalog.catalog_name)) &&
      alltrue([for id in [var.fabric_catalog.workspace_id, var.fabric_catalog.storage_reader_object_id, var.fabric_catalog.databricks_connection_id, var.fabric_catalog.storage_connection_id] :
      can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", id))])
    )
    error_message = "Supply a lower-case Unity Catalog name and the four connection, workspace and reader GUIDs."
  }
}

resource "azurerm_storage_container" "fabric_reporting" {
  count                 = var.fabric_catalog == null ? 0 : 1
  name                  = "smb-reporting"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_databricks_access_connector" "report_writer" {
  count               = length(azurerm_storage_container.fabric_reporting)
  name                = "ac-${var.workload}-${var.environment}-report"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  identity { type = "SystemAssigned" }
}

resource "azurerm_role_assignment" "report_writer" {
  count                = length(azurerm_storage_container.fabric_reporting)
  scope                = azurerm_storage_container.fabric_reporting[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_databricks_access_connector.report_writer[0].identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "report_delegator" {
  count                = length(azurerm_storage_container.fabric_reporting)
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Delegator"
  principal_id         = azurerm_databricks_access_connector.report_writer[0].identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "fabric_reader" {
  count                = length(azurerm_storage_container.fabric_reporting)
  scope                = azurerm_storage_container.fabric_reporting[0].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = var.fabric_catalog.storage_reader_object_id
  principal_type       = "ServicePrincipal"
}

output "fabric_catalog_contract" {
  value = var.fabric_catalog == null ? null : {
    workspaceId                     = var.fabric_catalog.workspace_id
    catalogName                     = var.fabric_catalog.catalog_name
    databricksWorkspaceConnectionId = var.fabric_catalog.databricks_connection_id
    storageConnectionId             = var.fabric_catalog.storage_connection_id
    accessConnectorId               = azurerm_databricks_access_connector.report_writer[0].id
    storageRoot                     = "abfss://smb-reporting@${azurerm_storage_account.main.name}.dfs.core.windows.net/"
  }
}
