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

run "existing_factory" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.private_finance) == 0 && module.factory_main.resource.public_network_enabled
    error_message = "The private workload must be opt-in."
  }
}

run "private_source_copy" {
  command = plan
  variables {
    factory_name = "adf-private-test"
    private_finance = {
      storageName      = "stfinanceingest123"
      sqlServerName    = "sql-finance-ingest-123"
      sqlAdminName     = "finance-sql-admins"
      sqlAdminObjectId = "00000000-0000-0000-0000-000000000001"
      networkCidr      = "10.89.0.0/24"
    }
  }
  assert {
    condition     = (!module.factory_main.resource.public_network_enabled && module.factory_main.resource.name == "adf-private-test" && azurerm_resource_group_template_deployment.private_finance[0].deployment_mode == "Incremental" && length(jsondecode(azurerm_resource_group_template_deployment.private_finance[0].template_content).variables.endpoints) == 5)
    error_message = "Disable public access and deploy private endpoints for both copy connectors, factory and portal."
  }
}
