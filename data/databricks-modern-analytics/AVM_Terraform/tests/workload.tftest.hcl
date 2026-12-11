mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test", location = "eastus2" }
  }

  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {}

run "smb_fabric_publication" {
  command = plan
  variables {
    fabric_catalog = {
      catalog_name             = "smb_retail"
      workspace_id             = "00000000-0000-0000-0000-000000000011"
      storage_reader_object_id = "00000000-0000-0000-0000-000000000022"
      databricks_connection_id = "00000000-0000-0000-0000-000000000033"
      storage_connection_id    = "00000000-0000-0000-0000-000000000044"
    }
  }
  override_resource {
    target          = azurerm_storage_account.main
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/stdbxdev" }
  }
  override_resource {
    target          = azurerm_storage_container.fabric_reporting
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/stdbxdev/blobServices/default/containers/smb-reporting" }
  }
  assert {
    condition = (
      azurerm_storage_container.fabric_reporting[0].name == "smb-reporting" &&
      azurerm_storage_container.fabric_reporting[0].container_access_type == "private" &&
      azurerm_databricks_access_connector.report_writer[0].identity[0].type == "SystemAssigned" &&
      azurerm_role_assignment.report_delegator[0].scope == azurerm_storage_account.main.id &&
      azurerm_role_assignment.report_delegator[0].role_definition_name == "Storage Blob Delegator" &&
      azurerm_role_assignment.report_writer[0].scope == azurerm_storage_container.fabric_reporting[0].id &&
      azurerm_role_assignment.report_writer[0].role_definition_name == "Storage Blob Data Contributor" &&
      azurerm_role_assignment.fabric_reader[0].scope == azurerm_storage_container.fabric_reporting[0].id &&
      azurerm_role_assignment.fabric_reader[0].principal_id == var.fabric_catalog.storage_reader_object_id &&
      azurerm_role_assignment.fabric_reader[0].role_definition_name == "Storage Blob Data Reader" &&
      output.fabric_catalog_contract.storageRoot == "abfss://smb-reporting@stdbxdev.dfs.core.windows.net/" &&
      output.fabric_catalog_contract.workspaceId == var.fabric_catalog.workspace_id
    )
    error_message = "Publish via the dedicated connector; grant the Fabric connection read access only to the reporting data."
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = length(azurerm_storage_container.fabric_reporting) == 0 && length(azurerm_databricks_access_connector.report_writer) == 0 && length(azurerm_role_assignment.fabric_reader) == 0 && output.fabric_catalog_contract == null
    error_message = "Enable the Fabric publication explicitly."
  }
  assert {
    condition     = module.databricks_main.name == "dbw-${var.workload}-${var.environment}" && module.databricks_main.resource.body.sku.name == "premium"
    error_message = "The databricks_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.databricks_main.name == "dbw-${var.workload}-${var.environment}" && module.databricks_main.resource.body.sku.name == "premium"
    error_message = "The databricks_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
