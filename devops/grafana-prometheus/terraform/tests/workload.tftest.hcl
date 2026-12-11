mock_provider "azurerm" {
  mock_resource "azurerm_monitor_workspace" {
    override_during = plan
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-grafana-dev/providers/Microsoft.Monitor/accounts/amp-grafana-dev"
    }
  }
}

run "standard_workspace" {
  command = plan

  assert {
    condition = (
      azurerm_dashboard_grafana.main.grafana_major_version == "12" &&
      azurerm_dashboard_grafana.main.sku == "Standard" &&
      one(azurerm_dashboard_grafana.main.azure_monitor_workspace_integrations).resource_id == azurerm_monitor_workspace.prometheus.id &&
      azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    )
    error_message = "Grafana 12 Standard must reference this starter's Prometheus workspace and include Log Analytics."
  }
}

run "existing_essential_workspace" {
  command = plan

  variables {
    grafana_sku       = "Essential"
    enable_monitoring = false
  }

  assert {
    condition = (
      azurerm_dashboard_grafana.main.grafana_major_version == "12" &&
      azurerm_dashboard_grafana.main.sku == "Essential" &&
      azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    )
    error_message = "An existing Essential workspace must retain its SKU and this starter's always-on monitoring."
  }
}
