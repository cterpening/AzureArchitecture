mock_provider "azurerm" {
}

override_resource {
  target          = azurerm_virtual_network.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Network/virtualNetworks/vnet-test" }
}

override_resource {
  target          = azurerm_network_security_group.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Network/networkSecurityGroups/nsg-test" }
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = azurerm_network_watcher_flow_log.main.target_resource_id == azurerm_virtual_network.main.id && length(azurerm_network_watcher_flow_log.main.traffic_analytics) == 1
    error_message = "Unexpected monitoring dependencies in default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_network_watcher_flow_log.main.traffic_analytics) == 0
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}

run "preserve_existing_nsg_target" {
  command = plan
  variables { use_existing_nsg_flow_log = true }
  assert {
    condition     = azurerm_network_watcher_flow_log.main.target_resource_id == azurerm_network_security_group.main.id
    error_message = "Legacy mode must retain the existing NSG target."
  }
}
