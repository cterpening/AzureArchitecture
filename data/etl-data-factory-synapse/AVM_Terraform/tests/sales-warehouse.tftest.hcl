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

variables {
  sql_admin_password = "Only-A-Local-Fixture-9"
}

run "warehouse_absent_by_default" {
  command = plan
  assert {
    condition     = length(azurerm_data_factory_pipeline.sales_warehouse) == 0 && length(azurerm_data_factory_linked_custom_service.sales_warehouse) == 0
    error_message = "The existing starter must remain unchanged without a reporting target."
  }
}

run "warehouse_on_existing_private_runtime" {
  command = plan
  variables {
    sales_warehouse = { server = "sample.database.windows.net", database = "sales", integration_runtime = "PrivateSqlRuntime" }
  }
  assert {
    condition = (
      jsondecode(azurerm_data_factory_linked_custom_service.sales_warehouse[0].type_properties_json).authenticationType == "SystemAssignedManagedIdentity" &&
      jsondecode(azurerm_data_factory_linked_custom_service.sales_warehouse[0].type_properties_json).database == "sales" &&
      one(azurerm_data_factory_linked_custom_service.sales_warehouse[0].integration_runtime).name == "PrivateSqlRuntime" &&
      azurerm_data_factory_pipeline.sales_warehouse[0].concurrency == 1 &&
      jsondecode(azurerm_data_factory_pipeline.sales_warehouse[0].activities_json)[0].linkedServiceName.referenceName == azurerm_data_factory_linked_custom_service.sales_warehouse[0].name &&
      jsondecode(azurerm_data_factory_pipeline.sales_warehouse[0].activities_json)[1].dependsOn[0].activity == "LoadDimensionAndFact"
    )
    error_message = "Bind the managed identity SQL service and sequence reporting after the data load."
  }
}
