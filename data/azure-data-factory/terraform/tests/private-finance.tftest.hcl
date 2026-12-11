mock_provider "azurerm" {}

run "existing_factory" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.private_finance) == 0 && azurerm_data_factory.main.public_network_enabled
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
    condition     = (!azurerm_data_factory.main.public_network_enabled && azurerm_data_factory.main.name == "adf-private-test" && azurerm_resource_group_template_deployment.private_finance[0].deployment_mode == "Incremental" && length(jsondecode(azurerm_resource_group_template_deployment.private_finance[0].template_content).variables.endpoints) == 5)
    error_message = "Disable public access and deploy private endpoints for both copy connectors, factory and portal."
  }
}
