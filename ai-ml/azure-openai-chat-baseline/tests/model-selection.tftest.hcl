mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
      object_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "random" {}

variables {
  project_name = "localtest"
  environment  = "dev"
}

run "existing_regional_models" {
  command = plan
  assert {
    condition = (
      azurerm_cognitive_account.openai.location == "eastus" &&
      azurerm_cognitive_deployment.gpt4.model[0].name == "gpt-4o" &&
      azurerm_cognitive_deployment.gpt4.model[0].version == "2024-11-20" &&
      azurerm_cognitive_deployment.gpt4.scale[0].type == "Standard" &&
      azurerm_cognitive_deployment.embedding.model[0].name == "text-embedding-3-large" &&
      azurerm_search_service.main.authentication_failure_mode == "http401WithBearerChallenge" &&
      azurerm_linux_web_app.main.public_network_access_enabled &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The existing regional model and monitoring defaults must remain usable."
  }
}

run "private_application_and_search" {
  command = plan
  variables {
    enable_private_endpoints = true
  }
  assert {
    condition = (
      !azurerm_linux_web_app.main.public_network_access_enabled &&
      !azurerm_search_service.main.public_network_access_enabled &&
      azurerm_search_service.main.authentication_failure_mode == "http401WithBearerChallenge" &&
      length(azurerm_private_endpoint.app_service) == 1 &&
      length(azurerm_private_endpoint.search) == 1
    )
    error_message = "Private mode must close both public endpoints and preserve managed identity access to Search."
  }
}

run "candidate_in_same_region_and_sku" {
  command = plan
  variables {
    gpt_model_name    = "gpt-5.1"
    gpt_model_version = "2025-11-13"
    enable_monitoring = false
  }
  assert {
    condition = (
      azurerm_cognitive_account.openai.location == "eastus" &&
      azurerm_cognitive_deployment.gpt4.model[0].name == "gpt-5.1" &&
      azurerm_cognitive_deployment.gpt4.model[0].version == "2025-11-13" &&
      azurerm_cognitive_deployment.gpt4.scale[0].type == "Standard" &&
      azurerm_cognitive_deployment.gpt4.name == "gpt-4o" &&
      azurerm_cognitive_deployment.embedding.model[0].version == "1" &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The local candidate must use the existing deployment boundary, alias and embedding model."
  }
}
