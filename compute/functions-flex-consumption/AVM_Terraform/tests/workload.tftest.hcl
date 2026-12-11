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
mock_provider "time" {}

run "default_workload" {
  command = plan
  assert {
    condition     = module.function_main.name == local.func_name && module.function_main.resource.body.properties.httpsOnly == true
    error_message = "The function_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.plan_flex.name == local.plan_name
    error_message = "The plan_flex module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.function_main.name == local.func_name && module.function_main.resource.body.properties.httpsOnly == true
    error_message = "The function_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.plan_flex.name == local.plan_name
    error_message = "The plan_flex module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "image_classification" {
  command = plan
  variables {
    content_foundry_account = "catalog-foundry"
  }
  assert {
    condition = (
      module.function_main.resource.body.properties.functionAppConfig.runtime.name == "python" &&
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
