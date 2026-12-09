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
  prefix = "avmtest01"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.cognitive_foundry.resource.sku_name == "S0" && module.cognitive_foundry.resource.public_network_access == "Enabled"
    error_message = "The cognitive_foundry module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.search_knowledge.resource.sku == "basic" && module.search_knowledge.resource.replica_count == 1
    error_message = "The search_knowledge module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.logs) == 1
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
    condition     = module.cognitive_foundry.resource.sku_name == "S0" && module.cognitive_foundry.resource.public_network_access == "Enabled"
    error_message = "The cognitive_foundry module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.search_knowledge.resource.sku == "basic" && module.search_knowledge.resource.replica_count == 1
    error_message = "The search_knowledge module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.logs) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
