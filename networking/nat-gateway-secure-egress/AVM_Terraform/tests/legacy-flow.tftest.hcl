mock_provider "azapi" {}
mock_provider "azurerm" {}
mock_provider "random" {}

variables {
  project_name    = "audit"
  resource_suffix = "demo01"
}

run "new_network" {
  command = plan

  assert {
    condition     = length(azurerm_network_watcher_flow_log.workload) == 0 && length(data.azurerm_network_watcher.legacy) == 0 && length(azurerm_log_analytics_workspace.main) == 1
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
    condition     = one(azurerm_network_watcher_flow_log.workload).network_watcher_name == "nw-audit-dev-demo01" && one(azurerm_network_watcher_flow_log.workload).resource_group_name == azurerm_resource_group.main.name && length(azurerm_network_watcher_flow_log.workload[0].traffic_analytics) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "An opted-in existing flow log can retain storage logging without workspace analytics."
  }
}

run "shared_regional_watcher" {
  command = plan
  variables {
    enable_legacy_nsg_flow_log = true
    legacy_network_watcher = {
      name                = "NetworkWatcher_eastus2"
      resource_group_name = "NetworkWatcherRG"
    }
  }
  assert {
    condition     = one(azurerm_network_watcher_flow_log.workload).network_watcher_name == "NetworkWatcher_eastus2" && one(azurerm_network_watcher_flow_log.workload).resource_group_name == "NetworkWatcherRG"
    error_message = "Continue using the original parent watcher for an existing flow log."
  }
}
