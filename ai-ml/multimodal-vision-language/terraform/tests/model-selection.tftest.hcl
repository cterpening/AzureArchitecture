mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {}

variables {
  project_name = "visiontest"
}

run "suggested_model" {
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
    condition     = azurerm_cognitive_account.openai.location == "eastus" && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "The default deployment must use East US and create its monitoring workspace."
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

run "explicit_model_and_alias" {
  command = plan
  variables {
    model_name         = "gpt-4o"
    model_version      = "2024-11-20"
    deployment_name    = "vision-chat"
    gpt4o_capacity_tpm = 7
    enable_monitoring  = false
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
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring must omit the workspace."
  }
}
