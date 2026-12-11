mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

mock_provider "random" {}

override_resource {
  target          = azurerm_eventgrid_domain.main
  override_during = plan
  values = {
    id       = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-test/providers/Microsoft.EventGrid/domains/test"
    identity = { principal_id = "00000000-0000-0000-0000-000000000005" }
  }
}

override_resource {
  target          = azurerm_servicebus_queue.inventory_updates
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-test/providers/Microsoft.ServiceBus/namespaces/sb-test/queues/inventory-updates" }
}

variables {
  project_name = "audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      azurerm_eventgrid_event_subscription.domain_to_sb.scope == azurerm_eventgrid_domain.main.id &&
      azurerm_eventgrid_event_subscription.domain_to_sb.service_bus_queue_id == azurerm_servicebus_queue.inventory_updates.id &&
      toset(azurerm_eventgrid_event_subscription.domain_to_sb.included_event_types) == toset(["inventory.updated", "inventory.low"]) &&
      azurerm_eventgrid_event_subscription.domain_to_sb.retry_policy[0].max_delivery_attempts == 30 &&
      azurerm_eventgrid_event_subscription.domain_to_sb.retry_policy[0].event_time_to_live == 1440 &&
      length(azurerm_eventgrid_event_subscription.domain_to_sb.delivery_identity) == 0 &&
      length(azurerm_eventgrid_event_subscription.domain_to_sb.storage_blob_dead_letter_destination) == 0
    )
    error_message = "Preserve the inventory queue, domain scope, both event types, 30 retries, 24-hour TTL and existing delivery settings."
  }

  assert {
    condition = (
      azurerm_storage_account.func.allow_nested_items_to_be_public &&
      azurerm_eventgrid_domain.main.identity[0].type == "SystemAssigned" &&
      azurerm_role_assignment.evg_sb_sender.principal_id == azurerm_eventgrid_domain.main.identity[0].principal_id &&
      azurerm_role_assignment.evg_sb_sender.role_definition_name == "Azure Service Bus Data Sender"
    )
    error_message = "Preserve the Function storage policy and the domain's system identity and sender role."
  }

  assert {
    condition = (
      azurerm_linux_function_app.dlq.site_config[0].application_stack[0].node_version == "22"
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
  variables { enable_monitoring = false }

  assert {
    condition = (
      azurerm_linux_function_app.dlq.site_config[0].application_stack[0].node_version == "22"
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
