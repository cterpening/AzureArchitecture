mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {
}

variables {
  on_premises_gateway_ip = "192.0.2.1"
  vpn_shared_key         = "Mock-Provider-Test-Only-92!"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_network_watcher.main) == 1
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
    condition     = length(azurerm_network_watcher.main) == 0
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}

run "existing_flow_logs_without_watcher" {
  command = plan
  variables {
    enable_network_watcher = false
    enable_nsg_flow_logs   = true
  }
  assert {
    condition     = length(azurerm_network_watcher_flow_log.dmz) == 0 && length(azurerm_network_watcher_flow_log.internal) == 0 && length(azurerm_storage_account.flow_logs) == 1
    error_message = "Disabling the watcher must remove both legacy log definitions and retain their storage."
  }
}
