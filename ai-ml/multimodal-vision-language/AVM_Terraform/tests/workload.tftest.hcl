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
mock_provider "random" {}
mock_provider "time" {}

variables {
  project_name = "avmtest"
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      azurerm_cognitive_deployment.gpt4o.name == "gpt-4o" &&
      output.openai_deployment_name == "gpt-4o" &&
      azurerm_cognitive_deployment.gpt4o.model[0].name == "gpt-5.1" &&
      azurerm_cognitive_deployment.gpt4o.model[0].version == "2025-11-13" &&
      azurerm_cognitive_deployment.gpt4o.sku[0].name == "Standard" &&
      azurerm_cognitive_deployment.gpt4o.sku[0].capacity == 10
    )
    error_message = "The suggested GPT-5.1 version must use regional Standard capacity and preserve the existing deployment alias."
  }
  assert {
    condition     = module.cognitive_openai.resource.kind == "OpenAI" && module.cognitive_openai.resource.sku_name == "S0"
    error_message = "The cognitive_openai module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cognitive_vision.resource.kind == "ComputerVision" && module.cognitive_vision.resource.sku_name == "S1"
    error_message = "The cognitive_vision module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cognitive_speech.resource.kind == "SpeechServices" && module.cognitive_speech.resource.sku_name == "S0"
    error_message = "The cognitive_speech module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "retain_existing_deployment" {
  command = plan
  variables {
    model_name    = "gpt-4o"
    model_version = "2024-11-20"
  }
  assert {
    condition = (
      azurerm_cognitive_deployment.gpt4o.name == "gpt-4o" &&
      output.openai_deployment_name == "gpt-4o" &&
      azurerm_cognitive_deployment.gpt4o.model[0].name == "gpt-4o" &&
      azurerm_cognitive_deployment.gpt4o.model[0].version == "2024-11-20" &&
      azurerm_cognitive_deployment.gpt4o.sku[0].name == "Standard" &&
      azurerm_cognitive_deployment.gpt4o.sku[0].capacity == 10
    )
    error_message = "Selecting the previous model and version alone must reproduce the original deployment alias, model, SKU and capacity."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
    model_name           = "gpt-4o"
    model_version        = "2024-11-20"
    deployment_name      = "vision-chat"
    gpt4o_capacity_tpm   = 7
  }
  assert {
    condition = (
      azurerm_cognitive_deployment.gpt4o.name == "vision-chat" &&
      output.openai_deployment_name == "vision-chat" &&
      azurerm_cognitive_deployment.gpt4o.model[0].name == "gpt-4o" &&
      azurerm_cognitive_deployment.gpt4o.model[0].version == "2024-11-20" &&
      azurerm_cognitive_deployment.gpt4o.sku[0].capacity == 7
    )
    error_message = "Callers must be able to select a model version, deployment alias and capacity independently."
  }
  assert {
    condition     = module.cognitive_openai.resource.kind == "OpenAI" && module.cognitive_openai.resource.sku_name == "S0"
    error_message = "The cognitive_openai module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cognitive_vision.resource.kind == "ComputerVision" && module.cognitive_vision.resource.sku_name == "S1"
    error_message = "The cognitive_vision module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cognitive_speech.resource.kind == "SpeechServices" && module.cognitive_speech.resource.sku_name == "S0"
    error_message = "The cognitive_speech module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
