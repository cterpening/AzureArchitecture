mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-4000-8000-000000000001" }
  }
}
mock_provider "random" {}
variables { project_name = "taxi" }

run "baseline" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.taxi_job) == 0 && length(azurerm_role_assignment.dbw_kv_reader) == 0 && length(azurerm_role_assignment.dbw_storage_contributor) == 0
    error_message = "The base starter must not register a job."
  }
}
run "registered_mlops_job" {
  command = plan
  variables {
    mlops_job = {
      identityId         = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.ManagedIdentity/userAssignedIdentities/register"
      cliVersion         = "2.77.0", name = "ship-test", clusterId = "1111-000001-test",
      runAsApplicationId = "00000000-0000-0000-0000-000000000002"
      configuration = {
        source_table     = "demo.logistics.shipments", source_version = 11, max_rows = 2000,
        prediction_table = "demo.logistics.predictions", model_name = "demo.logistics.duration",
        experiment       = "/Shared/ship-evaluation", strategy = "ridge", alpha = 1, max_mae = 10, min_improvement = 1
      }
    }
  }
  override_resource {
    target          = azurerm_databricks_workspace.main
    override_during = plan
    values = {
      workspace_url            = "adb-test.azuredatabricks.net", id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Databricks/workspaces/demo",
      storage_account_identity = []
    }
  }
  assert {
    condition = (
      jsondecode(azurerm_resource_group_template_deployment.mlops[0].parameters_content).profile.value == "shipment-mlops" &&
      jsondecode(azurerm_resource_group_template_deployment.mlops[0].parameters_content).workspaceHost.value == "adb-test.azuredatabricks.net" &&
      jsondecode(azurerm_resource_group_template_deployment.mlops[0].parameters_content).settings.value.configuration.source_version == 11 &&
      strcontains(jsondecode(azurerm_resource_group_template_deployment.mlops[0].parameters_content).notebook.value, "set_registered_model_alias")
    )
    error_message = "Wire the selected workspace, versioned data and MLflow notebook into the registration script."
  }
}

run "registration" {
  command = plan
  variables {
    data_principal_id = "00000000-0000-0000-0000-000000000004"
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
    values          = { workspace_url = "adb-test.azuredatabricks.net", id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Databricks/workspaces/demo", storage_account_identity = [] }
  }
  assert {
    condition = (azurerm_role_assignment.dbw_storage_contributor[0].principal_id == var.data_principal_id && azurerm_role_assignment.dbw_kv_reader[0].principal_id == var.data_principal_id && jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).workspaceHost.value == "adb-test.azuredatabricks.net" &&
      jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).settings.value.configuration.mode == "autoloader" &&
      strcontains(jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).notebook.value, "withWatermark") &&
    strcontains(jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].parameters_content).publisher.value, "/api/2.2/jobs/reset"))
    error_message = "Register the versioned notebook using this workspace and the selected input mode."
  }
}
