mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

mock_provider "random" {}

variables {
  project_name = "audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = azurerm_storage_account.flow_logs.allow_nested_items_to_be_public
    error_message = "The provider upgrade must preserve the account's existing allowance for container access policies."
  }

  assert {
    condition = (
      one(azurerm_monitor_diagnostic_setting.key_vault[0].enabled_metric).category == "AllMetrics" &&
      one(azurerm_monitor_diagnostic_setting.firewall[0].enabled_metric).category == "AllMetrics" &&
      one(azurerm_monitor_diagnostic_setting.vnet[0].enabled_metric).category == "AllMetrics" &&
      one(azurerm_monitor_diagnostic_setting.bastion[0].enabled_metric).category == "AllMetrics" &&
      one(azurerm_monitor_diagnostic_setting.firewall_pip[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition     = azurerm_key_vault.main.rbac_authorization_enabled
    error_message = "The vault must preserve Azure RBAC."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_role_assignment.identity_log_analytics) == 1 && length(azurerm_network_watcher_flow_log.workload) == 0
    error_message = "Unexpected monitoring dependencies in default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.key_vault) == 0 &&
      length(azurerm_monitor_diagnostic_setting.firewall) == 0 &&
      length(azurerm_monitor_diagnostic_setting.vnet) == 0 &&
      length(azurerm_monitor_diagnostic_setting.bastion) == 0 &&
      length(azurerm_monitor_diagnostic_setting.firewall_pip) == 0
    )
    error_message = "Disabling monitoring must remove the diagnostic settings."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_role_assignment.identity_log_analytics) == 0 && length(azurerm_network_watcher_flow_log.workload) == 0
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}

run "keep_existing_flow_log_without_analytics" {
  command = plan
  variables {
    enable_legacy_nsg_flow_log = true
    enable_monitoring          = false
  }
  assert {
    condition     = length(azurerm_network_watcher_flow_log.workload) == 1 && length(azurerm_network_watcher_flow_log.workload[0].traffic_analytics) == 0
    error_message = "The legacy flow log must continue writing to storage with monitoring disabled."
  }
}
