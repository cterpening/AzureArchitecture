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
mock_provider "time" {}

run "default_workload" {
  command = plan
  assert {
    condition = (
      module.audit_disk_encryption.policy_assignment_name == "audit-vm-disk-enc-${var.environment}" &&
      azurerm_resource_group_policy_exemption.dev_exemption.exemption_category == "Waiver" &&
      azurerm_resource_group_policy_exemption.dev_exemption.expires_on == var.exemption_expiry_date &&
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
      module.audit_disk_encryption.policy_assignment_name == "audit-vm-disk-enc-${var.environment}" &&
      azurerm_resource_group_policy_exemption.dev_exemption.exemption_category == "Waiver" &&
      azurerm_resource_group_policy_exemption.dev_exemption.expires_on == var.exemption_expiry_date &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}
