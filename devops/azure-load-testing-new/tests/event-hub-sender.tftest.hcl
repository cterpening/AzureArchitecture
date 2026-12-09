mock_provider "azurerm" {}

variables {
  enable_monitoring = false
}

override_resource {
  target          = azurerm_load_test.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-load/providers/Microsoft.LoadTestService/loadTests/alt-test"
    identity = {
      type         = "SystemAssigned"
      principal_id = "00000000-0000-4000-8000-000000000002"
      tenant_id    = "00000000-0000-4000-8000-000000000003"
      identity_ids = []
    }
  }
}

run "no_target" {
  command = plan
  assert {
    condition     = length(azurerm_role_assignment.event_hub_sender) == 0 && output.event_hub_environment == null
    error_message = "Existing users must opt in before granting Event Hubs access."
  }
}

run "single_entity_sender" {
  command = plan
  variables {
    event_hub_target = {
      subscription_id = "00000000-0000-4000-8000-000000000004"
      resource_group  = "rg-events"
      namespace       = "qa-events"
      name            = "telemetry"
    }
  }
  assert {
    condition = (
      azurerm_role_assignment.event_hub_sender[0].scope == "/subscriptions/00000000-0000-4000-8000-000000000004/resourceGroups/rg-events/providers/Microsoft.EventHub/namespaces/qa-events/eventhubs/telemetry" &&
      azurerm_role_assignment.event_hub_sender[0].principal_id == azurerm_load_test.main.identity[0].principal_id &&
      azurerm_role_assignment.event_hub_sender[0].role_definition_name == "Azure Event Hubs Data Sender" &&
      output.event_hub_environment.EVENTHUB_NAME == "telemetry"
    )
    error_message = "Only the engine's system identity may send at the designated entity scope."
  }
}

run "invalid_namespace" {
  command = plan
  variables {
    event_hub_target = {
      subscription_id = "00000000-0000-4000-8000-000000000004"
      resource_group  = "rg-events"
      namespace       = "invalid/path"
      name            = "telemetry"
    }
  }
  expect_failures = [var.event_hub_target]
}
