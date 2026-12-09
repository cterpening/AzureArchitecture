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

variables {
  capacity_administrators = ["fabric-admin@example.test"]
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.capacity_main.name == local.fabric_name
    error_message = "The capacity_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = azurerm_eventhub.main.partition_count == 4 && azurerm_eventhub.main.message_retention == 1
    error_message = "The workload event hub must retain its original partition count and retention window."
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
    condition     = module.capacity_main.name == local.fabric_name
    error_message = "The capacity_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = azurerm_eventhub.main.partition_count == 4 && azurerm_eventhub.main.message_retention == 1
    error_message = "The workload event hub must retain its original partition count and retention window."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
