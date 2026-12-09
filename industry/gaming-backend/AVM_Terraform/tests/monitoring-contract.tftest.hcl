mock_provider "time" {}
mock_provider "azapi" {}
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
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_role_assignment.aks_law_monitoring) == 1 && length(azurerm_kubernetes_cluster.main.oms_agent) == 1 && length(azurerm_monitor_diagnostic_setting.apim) == 1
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
    condition     = length(azurerm_role_assignment.aks_law_monitoring) == 0 && length(azurerm_kubernetes_cluster.main.oms_agent) == 0 && length(azurerm_monitor_diagnostic_setting.apim) == 0
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}
