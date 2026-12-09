mock_provider "azurerm" {}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      azurerm_service_plan.flex.sku_name == "FC1" &&
      azurerm_function_app_flex_consumption.main.runtime_name == "dotnet-isolated" &&
      azurerm_function_app_flex_consumption.main.runtime_version == var.dotnet_version &&
      azurerm_function_app_flex_consumption.main.storage_authentication_type == "SystemAssignedIdentity" &&
      azurerm_function_app_flex_consumption.main.storage_container_type == "blobContainer" &&
      azurerm_storage_container.releases.container_access_type == "private" &&
      azurerm_role_assignment.host_storage.role_definition_name == "Storage Blob Data Owner" &&
      length(azurerm_application_insights.main) == (var.enable_monitoring ? 1 : 0)
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables {
    enable_monitoring = false
    dotnet_version    = "10.0"
  }

  assert {
    condition = (
      azurerm_service_plan.flex.sku_name == "FC1" &&
      azurerm_function_app_flex_consumption.main.runtime_name == "dotnet-isolated" &&
      azurerm_function_app_flex_consumption.main.runtime_version == var.dotnet_version &&
      azurerm_function_app_flex_consumption.main.storage_authentication_type == "SystemAssignedIdentity" &&
      azurerm_function_app_flex_consumption.main.storage_container_type == "blobContainer" &&
      azurerm_storage_container.releases.container_access_type == "private" &&
      azurerm_role_assignment.host_storage.role_definition_name == "Storage Blob Data Owner" &&
      length(azurerm_application_insights.main) == (var.enable_monitoring ? 1 : 0)
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
