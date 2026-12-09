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
  resource_suffix = "avm01"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.cognitive_doc_intelligence.resource.kind == "FormRecognizer" && module.cognitive_doc_intelligence.resource.sku_name == "S0"
    error_message = "The cognitive_doc_intelligence module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cognitive_openai.resource.kind == "OpenAI" && module.cognitive_openai.resource.sku_name == "S0"
    error_message = "The cognitive_openai module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.search_main.resource.sku == "standard" && module.search_main.resource.replica_count == 1
    error_message = "The search_main module must preserve the starter workload configuration."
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
    condition     = module.cognitive_doc_intelligence.resource.kind == "FormRecognizer" && module.cognitive_doc_intelligence.resource.sku_name == "S0"
    error_message = "The cognitive_doc_intelligence module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cognitive_openai.resource.kind == "OpenAI" && module.cognitive_openai.resource.sku_name == "S0"
    error_message = "The cognitive_openai module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.search_main.resource.sku == "standard" && module.search_main.resource.replica_count == 1
    error_message = "The search_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
