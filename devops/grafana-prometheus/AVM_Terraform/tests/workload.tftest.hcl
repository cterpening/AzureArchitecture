mock_provider "random" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults        = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      var.grafana_sku == "Standard" ? module.grafana[0].name == local.grafana_name : azurerm_dashboard_grafana.legacy[0].sku == var.grafana_sku
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true

  }
  assert {
    condition = (
      var.grafana_sku == "Standard" ? module.grafana[0].name == local.grafana_name : azurerm_dashboard_grafana.legacy[0].sku == var.grafana_sku
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}

run "legacy_essential_sku" {
  command = plan
  variables { grafana_sku = "Essential" }
  assert {
    condition     = length(module.grafana) == 0 && azurerm_dashboard_grafana.legacy[0].sku == "Essential"
    error_message = "The original Essential SKU selection must keep its existing provider path."
  }
}
