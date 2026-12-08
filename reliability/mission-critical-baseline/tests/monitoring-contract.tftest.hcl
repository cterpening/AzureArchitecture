# AzureRM's mock returns an empty kubelet_identity on system-assigned AKS.
# Target the terminal resources and dependencies except the kubelet's Key Vault
# policy. terraform validate still checks the complete configuration.
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}

mock_provider "random" {}

variables {
  project_name = "audit"
}

run "default_monitoring" {
  command = plan

  plan_options {
    target = [
      azurerm_cdn_frontdoor_security_policy.main,
      azurerm_cosmosdb_sql_container.events,
      azurerm_eventhub.health_events,
      azurerm_key_vault.main,
      azurerm_kubernetes_cluster.secondary,
      azurerm_kubernetes_cluster_node_pool.user_primary,
      azurerm_monitor_diagnostic_setting.aks_primary_diag,
      azurerm_monitor_diagnostic_setting.cosmos_diag,
      azurerm_monitor_diagnostic_setting.main,
    ]
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      length(azurerm_kubernetes_cluster.primary.oms_agent) == 1 &&
      length(azurerm_kubernetes_cluster.secondary.oms_agent) == 1 &&
      length(azurerm_monitor_diagnostic_setting.main) == 1 &&
      length(azurerm_monitor_diagnostic_setting.aks_primary_diag) == 1 &&
      length(azurerm_monitor_diagnostic_setting.cosmos_diag) == 1
    )
    error_message = "Both AKS monitoring agents, all three diagnostics and the workspace must follow enable_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  plan_options {
    target = [
      azurerm_cdn_frontdoor_security_policy.main,
      azurerm_cosmosdb_sql_container.events,
      azurerm_eventhub.health_events,
      azurerm_key_vault.main,
      azurerm_kubernetes_cluster.secondary,
      azurerm_kubernetes_cluster_node_pool.user_primary,
      azurerm_monitor_diagnostic_setting.aks_primary_diag,
      azurerm_monitor_diagnostic_setting.cosmos_diag,
      azurerm_monitor_diagnostic_setting.main,
    ]
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_kubernetes_cluster.primary.oms_agent) == 0 &&
      length(azurerm_kubernetes_cluster.secondary.oms_agent) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.aks_primary_diag) == 0 &&
      length(azurerm_monitor_diagnostic_setting.cosmos_diag) == 0
    )
    error_message = "Both AKS monitoring agents, all three diagnostics and the workspace must follow enable_monitoring."
  }
}
