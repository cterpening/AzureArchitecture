mock_provider "azurerm" {}

override_resource {
  target          = azurerm_key_vault.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit/providers/Microsoft.KeyVault/vaults/kv-audit" }
}

run "diagnostics_on" {
  command = plan

  assert {
    condition     = !azurerm_key_vault.main.rbac_authorization_enabled
    error_message = "The sovereign vault must retain its access policy authorization model."
  }

  assert {
    condition     = azurerm_monitor_diagnostic_setting.main[0].target_resource_id == azurerm_key_vault.main.id
    error_message = "Diagnostics must target the Microsoft.KeyVault/vaults resource that this starter creates."
  }

  assert {
    condition = (
      toset([for log in azurerm_monitor_diagnostic_setting.main[0].enabled_log : log.category]) == toset(["AuditEvent"]) &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "The diagnostic setting must request the supported log and metric categories."
  }
}

run "diagnostics_off" {
  command = plan

  variables {
    enable_monitoring = false
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring must omit the diagnostic setting and workspace."
  }
}
