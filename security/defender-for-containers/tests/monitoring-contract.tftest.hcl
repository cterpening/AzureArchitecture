mock_provider "azurerm" {
}

variables { log_retention_days = 60 }

run "default_monitoring" {
  command = plan

  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition = (
      !azurerm_kubernetes_cluster.main.oidc_issuer_enabled &&
      one(azurerm_kubernetes_cluster.main.node_provisioning_profile).mode == "Manual" &&
      one(azurerm_kubernetes_cluster.main.default_node_pool).node_count == 2
    )
    error_message = "AKS must retain the original issuer setting and fixed-size system pool with manual provisioning."
  }

  assert {
    condition     = azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 1 && azurerm_log_analytics_workspace.main.retention_in_days == 60 && length(azurerm_kubernetes_cluster.main.microsoft_defender) == 1
    error_message = "Unexpected monitoring dependencies in default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && azurerm_log_analytics_workspace.main.retention_in_days == 60 && length(azurerm_kubernetes_cluster.main.microsoft_defender) == 1
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}

run "preserve_enabled_oidc_issuer" {
  command = plan
  variables { oidc_issuer_enabled = true }

  assert {
    condition     = azurerm_kubernetes_cluster.main.oidc_issuer_enabled
    error_message = "An existing cluster with OIDC enabled must keep its issuer."
  }
}
