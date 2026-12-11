mock_provider "azurerm" {}
mock_provider "random" {}

variables {
  project_name    = "audit"
  resource_suffix = "demo01"
}

override_resource {
  target          = azurerm_network_security_group.workload
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/workload" }
}

override_resource {
  target          = azurerm_storage_account.flow_logs
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/flowlogs" }
}

run "new_network" {
  command = plan

  assert {
    condition     = length(azurerm_network_watcher_flow_log.workload) == 0 && length(data.azurerm_network_watcher.legacy) == 0 && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "A new network should have its workspace and omit legacy NSG flow logging."
  }
  assert {
    condition = (
      azurerm_subnet.workload.private_endpoint_network_policies == "Enabled" &&
      azurerm_subnet.bastion.private_endpoint_network_policies == "Enabled" &&
      azurerm_storage_account.flow_logs.allow_nested_items_to_be_public &&
      azurerm_storage_account.flow_logs.cross_tenant_replication_enabled
    )
    error_message = "Retain the former subnet network policies and flow storage account settings."
  }
}

run "existing_flow_without_traffic_analytics" {
  command = plan
  variables {
    enable_legacy_nsg_flow_log = true
    flow_log_retention_days    = 30
    enable_monitoring          = false
  }

  assert {
    condition     = one(azurerm_network_watcher_flow_log.workload).network_watcher_name == "nw-audit-dev-demo01" && one(azurerm_network_watcher_flow_log.workload).resource_group_name == azurerm_resource_group.main.name && length(azurerm_network_watcher_flow_log.workload[0].traffic_analytics) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "An opted-in existing flow log can retain storage logging without workspace analytics."
  }
  assert {
    condition = (
      one(azurerm_network_watcher_flow_log.workload).target_resource_id == azurerm_network_security_group.workload.id &&
      one(azurerm_network_watcher_flow_log.workload).storage_account_id == azurerm_storage_account.flow_logs.id &&
      one(azurerm_network_watcher_flow_log.workload).version == 2 &&
      one(azurerm_network_watcher_flow_log.workload).enabled &&
      one(one(azurerm_network_watcher_flow_log.workload).retention_policy).enabled &&
      one(one(azurerm_network_watcher_flow_log.workload).retention_policy).days == 30
    )
    error_message = "Keep the existing NSG target, storage, version and retention when the watcher is adopted."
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
