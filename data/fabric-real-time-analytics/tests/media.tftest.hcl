mock_provider "azurerm" {}

run "baseline" {
  command = plan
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
