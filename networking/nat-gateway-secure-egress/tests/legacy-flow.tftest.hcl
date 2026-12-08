mock_provider "azurerm" {}
mock_provider "random" {}

variables {
  project_name = "audit"
}

run "new_network" {
  command = plan

  assert {
    condition     = length(azurerm_network_watcher_flow_log.workload) == 0 && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "A new network should have its workspace and omit legacy NSG flow logging."
  }
}

run "existing_flow_without_traffic_analytics" {
  command = plan
  variables {
    enable_legacy_nsg_flow_log = true
    enable_monitoring          = false
  }

  assert {
    condition     = length(azurerm_network_watcher_flow_log.workload) == 1 && length(azurerm_network_watcher_flow_log.workload[0].traffic_analytics) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "An opted-in existing flow log can retain storage logging without workspace analytics."
  }
}
