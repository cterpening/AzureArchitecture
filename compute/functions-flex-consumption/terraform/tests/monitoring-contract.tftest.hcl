mock_provider "azurerm" {}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      length(azurerm_storage_account.sci) == 0 &&
      !contains(keys(azurerm_function_app_flex_consumption.main.app_settings), "SCI_STORAGE_BLOB_ENDPOINT")
    )
    error_message = "The generic Flex host must keep the optional carbon measurement lake disabled."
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
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "carbon_measurement_lake" {
  command = plan
  variables {
    sci_storage_account_name = "scimeasurementsexample01"
  }
  assert {
    condition = (
      azurerm_storage_account.sci[0].is_hns_enabled &&
      !azurerm_storage_account.sci[0].shared_access_key_enabled &&
      toset(keys(azurerm_storage_container.sci)) == toset(["measurements", "scores"]) &&
      toset(keys(azurerm_role_assignment.sci)) == toset(["measurements", "scores"]) &&
      alltrue([for grant in azurerm_role_assignment.sci : grant.role_definition_name == "Storage Blob Data Contributor"]) &&
      contains(keys(azurerm_function_app_flex_consumption.main.app_settings), "SCI_STORAGE_BLOB_ENDPOINT")
    )
    error_message = "The worker needs its lake endpoint and container-scoped grants for both measurement artifacts."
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

run "image_classification" {
  command = plan
  variables {
    content_foundry_account = "catalog-foundry"
  }
  assert {
    condition = (
      azurerm_function_app_flex_consumption.main.runtime_name == "python" &&
      local.content_settings.CONTENT_FOUNDRY_URL == "https://catalog-foundry.cognitiveservices.azure.com" &&
      length(azurerm_resource_group_template_deployment.content) == 1 &&
      !contains(keys(local.content_settings), "CONTENT_MAPPING_DEPLOYMENT") &&
      length([for r in jsondecode(azurerm_resource_group_template_deployment.content[0].template_content).resources : r if endswith(r.type, "/blobServices/containers") && strcontains(r.name, "content-input") && r.properties.publicAccess == "None"]) == 1
    )
    error_message = "The optional content worker requires a Python host, Foundry endpoint and private ingestion."
  }
}

run "multimodal_intake" {
  command = plan
  variables {
    content_foundry_account    = "catalog-foundry"
    content_mapping_deployment = "intake-model"
  }
  assert {
    condition = (
      local.content_settings.CONTENT_MAPPING_DEPLOYMENT == "intake-model" &&
      local.content_settings.CONTENT_OPENAI_URL == "https://catalog-foundry.openai.azure.com" &&
      length(azurerm_resource_group_template_deployment.content) == 1
    )
    error_message = "The document and audio mapper requires the configured deployment and OpenAI endpoint."
  }
}

run "mapping_requires_foundry" {
  command = plan
  variables { content_mapping_deployment = "intake-model" }
  expect_failures = [azurerm_resource_group.main]
}
