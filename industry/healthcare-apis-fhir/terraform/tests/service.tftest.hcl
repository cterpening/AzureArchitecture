mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {}

variables {
  project_name    = "clinic"
  environment     = "dev"
  resource_suffix = "abc123"
}

run "endpoint_and_export" {
  command = plan
  assert {
    condition = (
      azurerm_healthcare_workspace.main.name == "hdwsclinicdevabc123" &&
      azurerm_healthcare_fhir_service.main.name == "fhir-clinic-dev-abc123" &&
      output.fhir_service_url == "https://hdwsclinicdevabc123-fhir-clinic-dev-abc123.fhir.azurehealthcareapis.com" &&
      one(azurerm_healthcare_fhir_service.main.authentication).audience == output.fhir_service_url &&
      azurerm_healthcare_fhir_service.main.configuration_export_storage_account_name == azurerm_storage_account.fhir_export.name &&
      azurerm_role_assignment.fhir_storage_contributor.role_definition_name == "Storage Blob Data Contributor" &&
      length(azurerm_monitor_diagnostic_setting.fhir_diag) == 1
    )
    error_message = "Short names must stay stable and both the FHIR token audience and export account must use the deployed resource names."
  }
}

run "long_names" {
  command = plan
  variables {
    project_name      = "abcdefghijkl"
    environment       = "staging"
    resource_suffix   = "abcdefghijklm"
    enable_monitoring = false
  }
  assert {
    condition = (
      alltrue([for n in values(local.resource_names) : length(n) <= 24]) &&
      length(distinct(values(local.resource_names))) == 5 &&
      can(regex("^[a-z0-9]+$", azurerm_storage_account.fhir_export.name)) &&
      length(azurerm_monitor_diagnostic_setting.fhir_diag) == 0
    )
    error_message = "Each overlength name must retain a distinct bounded name and monitoring must remain optional."
  }
}
