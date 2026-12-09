mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-4000-8000-000000000001" }
  }
}

run "baseline" {
  command = plan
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
