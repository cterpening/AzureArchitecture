mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
      object_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "random" {}

variables { resource_group_name = "rg-test" }

run "vault_access_policies" {
  command = plan
  assert {
    condition = (
      !azurerm_key_vault.main.rbac_authorization_enabled &&
      toset(azurerm_key_vault_access_policy.apim.secret_permissions) == toset(["Get", "List"]) &&
      one(azurerm_monitor_diagnostic_setting.key_vault[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "APIM must keep read-only secret access through its vault policy and the vault must export metrics."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.key_vault) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring should skip the workspace and vault diagnostics."
  }
}
