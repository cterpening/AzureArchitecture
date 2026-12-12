mock_provider "azurerm" {}
variables {
  namespace_id       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/pilot/providers/Microsoft.EventHub/namespaces/pilot"
  hub_name           = "qlik-pilot"
  sender_object_id   = "22222222-2222-2222-2222-222222222222"
  receiver_object_id = "33333333-3333-3333-3333-333333333333"
}
run "precisely_capture" {
  command = plan
  variables { hub_name = "precisely-pilot" }
  assert {
    condition = (azurerm_eventhub.changes.name == "precisely-pilot" &&
      azurerm_eventhub.changes.partition_count == 1 &&
    azurerm_eventhub.changes.retention_description[0].retention_time_in_hours == 168)
    error_message = "Keep the Precisely source ordered with seven days for replay."
  }
}
run "ordered_capture" {
  command = plan
  assert {
    condition = (azurerm_eventhub.changes.partition_count == 1 && azurerm_eventhub.changes.name == var.hub_name &&
      azurerm_role_assignment.send.role_definition_name == "Azure Event Hubs Data Sender" &&
    azurerm_role_assignment.receive.role_definition_name == "Azure Event Hubs Data Receiver")
    error_message = "Use a dedicated ordered topic with task and reader identities."
  }
}
