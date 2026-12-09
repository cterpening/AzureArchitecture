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
      azurerm_storage_account.assessment.allow_nested_items_to_be_public &&
      azurerm_storage_container.results.container_access_type == "private"
    )
    error_message = "The assessment account must retain its existing permission for container-level access settings and keep assessment results private."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.vault) == 1 && one(azurerm_monitor_diagnostic_setting.vault[0].enabled_log).category == "AuditEvent"
    error_message = "Unexpected diagnostic settings for default_monitoring."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.vault) == 0
    error_message = "Unexpected diagnostic settings for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
