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

variables {
  project_name    = "avmtest"
  resource_suffix = "avmtest01"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.databricks_main.name == "dbw-${var.project_name}-${var.environment}-${local.resource_suffix}" && module.databricks_main.resource.body.sku.name == var.databricks_sku
    error_message = "The databricks_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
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
  override_module {
    target          = module.databricks_main
    override_during = plan
    outputs = {
      databricks_workspace_url = "adb-test.azuredatabricks.net", name = "dbw-test",
      resource_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Databricks/workspaces/demo",
      resource                 = { name = "dbw-test", body = { sku = { name = "premium" } } }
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

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.databricks_main.name == "dbw-${var.project_name}-${var.environment}-${local.resource_suffix}" && module.databricks_main.resource.body.sku.name == var.databricks_sku
    error_message = "The databricks_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
