mock_provider "azurerm" {}

run "default_workspace" {
  command = plan

  assert {
    condition = (
      azurerm_dashboard_grafana.main.grafana_major_version == "12" &&
      azurerm_dashboard_grafana.main.sku == "Standard" &&
      azurerm_dashboard_grafana.main.identity[0].type == "SystemAssigned" &&
      azurerm_dashboard_grafana.main.deterministic_outbound_ip_enabled &&
      length(azurerm_monitor_diagnostic_setting.main) == 1
    )
    error_message = "The default workspace needs Grafana 12 Standard, managed identity, deterministic egress and diagnostics."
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
