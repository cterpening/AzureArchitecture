mock_provider "azurerm" {
  mock_resource "azurerm_eventhub" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-operate/providers/Microsoft.EventHub/namespaces/agencyops/eventhubs/tic-firewall-pilot" }
  }
}
variables {
  firewall_id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-operate/providers/Microsoft.Network/azureFirewalls/pilot-fw"
  namespace_id          = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-operate/providers/Microsoft.EventHub/namespaces/agencyops"
  diagnostics_rule_name = "monitor-export"
  location              = "eastus2"
  environment           = "dev"
  owner                 = "agency-ops"
  cost_center           = "CC-100"
}
run "firewall_to_receiver" {
  command = plan
  assert {
    condition     = azurerm_monitor_diagnostic_setting.export.target_resource_id == var.firewall_id && one(azurerm_monitor_diagnostic_setting.export.enabled_log).category == "AzureFirewallNetworkRule" && azurerm_monitor_diagnostic_setting.export.eventhub_name == "tic-firewall-pilot" && azurerm_role_assignment.receiver.role_definition_name == "Azure Event Hubs Data Receiver" && azurerm_role_assignment.receiver.scope == azurerm_eventhub.pilot.id && azurerm_eventhub_consumer_group.witness.name == "agency-witness"
    error_message = "Export only network rule logs to the dedicated hub and scope receiver access there."
  }
}
run "wrong_source" {
  command = plan
  variables { firewall_id = "/subscriptions/example/resourceGroups/pilot" }
  expect_failures = [var.firewall_id]
}
run "wrong_destination" {
  command = plan
  variables { namespace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-operate/providers/Microsoft.Storage/storageAccounts/agencyops" }
  expect_failures = [var.namespace_id]
}
