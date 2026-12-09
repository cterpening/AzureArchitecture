mock_provider "azurerm" {}

run "existing_multi_tenant_registration" {
  command = plan
  assert {
    condition = (
      azurerm_bot_channels_registration.main.microsoft_app_type == "MultiTenant" &&
      azurerm_bot_channels_registration.main.microsoft_app_tenant_id == null &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "Existing multi-tenant registrations must retain their identity mode and diagnostic metrics."
  }
}

run "single_tenant_registration" {
  command = plan
  variables {
    enable_monitoring       = false
    microsoft_app_tenant_id = "00000000-0000-0000-0000-000000000001"
  }
  assert {
    condition = (
      azurerm_bot_channels_registration.main.microsoft_app_type == "SingleTenant" &&
      azurerm_bot_channels_registration.main.microsoft_app_tenant_id == var.microsoft_app_tenant_id &&
      length(azurerm_monitor_diagnostic_setting.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The supplied tenant must identify the single-tenant registration, and monitoring opt-out must remove diagnostics."
  }
}
