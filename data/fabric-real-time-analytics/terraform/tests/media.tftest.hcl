mock_provider "azurerm" {}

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

run "baseline" {
  command = plan
  assert {
    condition     = length(azurerm_servicebus_namespace.retail) == 0
    error_message = "Retail ingestion is opt-in."
  }
  assert {
    condition = (length(azurerm_eventhub_consumer_group.media) == 0 &&
      length(azurerm_role_assignment.media_sender) == 0 && length(azurerm_role_assignment.media_receiver) == 0 &&
    jsondecode(azurerm_resource_group_template_deployment.fabric_capacity.template_content).resources[0].name == "fabricfabricrtadev")
    error_message = "Base deployment must use a valid capacity name and leave the media path disabled."
  }
}

run "media_enabled" {
  command = plan
  variables {
    media_qoe = {
      workspace_identity_id = "00000000-0000-0000-0000-000000000001"
      producer_identity_id  = "00000000-0000-0000-0000-000000000002"
    }
    capacity_administrators = ["admin@example.org"]
  }
  override_resource {
    target          = azurerm_eventhub.main
    override_during = plan
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000010/resourceGroups/demo/providers/Microsoft.EventHub/namespaces/example/eventhubs/evh-realtime"
    }
  }
  assert {
    condition = (azurerm_eventhub_consumer_group.media[0].name == "media-qoe" &&
      azurerm_role_assignment.media_sender[0].scope == azurerm_eventhub.main.id &&
      azurerm_role_assignment.media_receiver[0].scope == azurerm_eventhub.main.id &&
      azurerm_role_assignment.media_sender[0].principal_id == var.media_qoe.producer_identity_id &&
      azurerm_role_assignment.media_receiver[0].principal_id == var.media_qoe.workspace_identity_id &&
      azurerm_role_assignment.media_sender[0].role_definition_name == "Azure Event Hubs Data Sender" &&
      azurerm_role_assignment.media_receiver[0].role_definition_name == "Azure Event Hubs Data Receiver" &&
    jsondecode(azurerm_resource_group_template_deployment.fabric_capacity.template_content).resources[0].properties.administration.members[0] == "admin@example.org")
    error_message = "The two identities require distinct hub-level permissions and a dedicated reader group."
  }
}
