mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-4000-8000-000000000001" }
  }
}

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

run "baseline" {
  command = plan
  assert {
    condition     = length(azurerm_storage_container.fabric_reporting) == 0 && length(azurerm_databricks_access_connector.report_writer) == 0 && length(azurerm_role_assignment.fabric_reader) == 0 && output.fabric_catalog_contract == null
    error_message = "Enable the Fabric publication explicitly."
  }
  assert {
    condition     = length(azurerm_resource_group_template_deployment.taxi_job) == 0
    error_message = "The base starter must not register a job."
  }
}
run "registration" {
  command = plan
  variables {
    taxi_job = {
      identityId         = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.ManagedIdentity/userAssignedIdentities/register"
      cliVersion         = "2.77.0"
      name               = "taxi-test"
      clusterId          = "1111-000001-test"
      runAsApplicationId = "00000000-0000-0000-0000-000000000002"
      configuration = {
        mode        = "autoloader", bronze = "/Volumes/demo/taxi/bronze", silver = "/Volumes/demo/taxi/silver", gold = "/Volumes/demo/taxi/gold",
        checkpoints = "/Volumes/demo/taxi/state", zones = "/Volumes/demo/taxi/source/zones.csv", landing = "/Volumes/demo/taxi/source"
      }
    }
  }
  override_resource {
    target          = azurerm_databricks_workspace.main
    override_during = plan
    values          = { workspace_url = "adb-test.azuredatabricks.net" }
  }
  assert {
    condition = (jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).workspaceHost.value == "adb-test.azuredatabricks.net" &&
      jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).settings.value.configuration.mode == "autoloader" &&
      strcontains(jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).notebook.value, "withWatermark") &&
    strcontains(jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).publisher.value, "/api/2.2/jobs/reset"))
    error_message = "Register the versioned notebook using this workspace and the selected input mode."
  }
}
