mock_provider "azurerm" {}

run "manual_system_pool" {
  command = plan
  variables { node_count = 3 }
  assert {
    condition = (
      one(azurerm_kubernetes_cluster.main.node_provisioning_profile).mode == "Manual" &&
      !azurerm_kubernetes_cluster.main.oidc_issuer_enabled &&
      one(azurerm_kubernetes_cluster.main.default_node_pool).node_count == 3 &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "The system pool must honor the requested size and export cluster metrics."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring should skip the workspace and cluster diagnostics."
  }
}
