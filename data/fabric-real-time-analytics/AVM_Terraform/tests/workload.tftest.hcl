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

run "retail_inventory" {
  command = plan
  variables {
    retail_service_bus = {
      namespace_name = "sb-retail-demo"
      producer_id    = "00000000-0000-0000-0000-000000000023"
    }
  }
  override_resource {
    target          = azurerm_servicebus_topic.retail[0]
    override_during = plan
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000010/resourceGroups/demo/providers/Microsoft.ServiceBus/namespaces/sb-retail-demo/topics/retail-events"
    }
  }
  assert {
    condition = (azurerm_servicebus_namespace.retail[0].sku == "Standard" &&
      azurerm_servicebus_topic.retail[0].name == "retail-events" &&
      azurerm_servicebus_subscription.retail[0].name == "fabric-inventory" &&
      azurerm_servicebus_subscription.retail[0].topic_id == azurerm_servicebus_topic.retail[0].id &&
      azurerm_servicebus_subscription.retail[0].dead_lettering_on_message_expiration &&
      azurerm_servicebus_namespace_authorization_rule.fabric_listen[0].listen &&
      !azurerm_servicebus_namespace_authorization_rule.fabric_listen[0].send &&
      !azurerm_servicebus_namespace_authorization_rule.fabric_listen[0].manage &&
      azurerm_role_assignment.retail_sender[0].scope == azurerm_servicebus_topic.retail[0].id &&
      azurerm_role_assignment.retail_sender[0].principal_id == var.retail_service_bus.producer_id &&
    azurerm_role_assignment.retail_sender[0].role_definition_name == "Azure Service Bus Data Sender")
    error_message = "Inventory needs an isolated subscription, listen-only Fabric credentials and a topic-scoped sender."
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = length(azurerm_servicebus_namespace.retail) == 0
    error_message = "Retail ingestion is opt-in."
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
