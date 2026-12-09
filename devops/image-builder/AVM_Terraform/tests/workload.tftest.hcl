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
      module.image_template.name == local.template_name &&
      module.image_template.location == local.location &&
      length(jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 1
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
      module.image_template.name == local.template_name &&
      module.image_template.location == local.location &&
      length(jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}
