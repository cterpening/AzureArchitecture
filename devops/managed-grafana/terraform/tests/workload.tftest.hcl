mock_provider "random" {}
mock_provider "azurerm" {
  mock_data "azurerm_subscription" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      object_id       = "00000000-0000-0000-0000-000000000002"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}

variables { project_name = "grafana" }

run "default_workspace" {
  command = plan

  assert {
    condition = (
      azurerm_dashboard_grafana.main.grafana_major_version == "12" &&
      azurerm_dashboard_grafana.main.sku == "Standard" &&
      azurerm_dashboard_grafana.main.identity[0].type == "SystemAssigned" &&
      azurerm_role_assignment.grafana_monitoring_reader.scope == data.azurerm_subscription.current.id &&
      length(azurerm_monitor_diagnostic_setting.main) == 1
    )
    error_message = "The default workspace needs Grafana 12 Standard, managed identity, subscription monitoring access and diagnostics."
  }
}

run "existing_major_and_monitoring_opt_out" {
  command = plan

  variables {
    grafana_major_version = "13"
    enable_monitoring     = false
  }

  assert {
    condition = (
      azurerm_dashboard_grafana.main.grafana_major_version == "13" &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0
    )
    error_message = "Grafana 13 workspaces must retain their major and honor monitoring opt-out."
  }
}
