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

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      one(azurerm_monitor_diagnostic_setting.firewall[0].enabled_metric).category == "AllMetrics" &&
      one(azurerm_monitor_diagnostic_setting.kv[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition     = !azurerm_key_vault.main.rbac_authorization_enabled
    error_message = "The vault must preserve access-policy authorization."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.firewall) == 0 &&
      length(azurerm_monitor_diagnostic_setting.kv) == 0
    )
    error_message = "Disabling monitoring must remove the diagnostic settings."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
