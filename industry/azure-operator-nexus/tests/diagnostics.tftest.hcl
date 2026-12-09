mock_provider "azurerm" {}

override_resource {
  target          = azurerm_resource_group.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit" }
}

run "diagnostics_on" {
  command = plan

  assert {
    condition = azurerm_monitor_diagnostic_setting.main[0].target_resource_id == format("%s/providers/%s/%s", azurerm_resource_group.main.id,
      jsondecode(azurerm_resource_group_template_deployment.nexus_cluster.template_content).resources[0].type,
    jsondecode(azurerm_resource_group_template_deployment.nexus_cluster.template_content).resources[0].name)
    error_message = "Diagnostics must target the Microsoft.NetworkCloud/clusters resource that this starter creates."
  }

  assert {
    condition = (
      toset([for log in azurerm_monitor_diagnostic_setting.main[0].enabled_log : log.category]) == toset(["CustomerContainerLogs", "IdracContainerLogs", "KubeAPIAudit", "PlatformOperations", "VMOrchestrationLogs"]) &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "The diagnostic setting must request the supported log and metric categories."
  }
}

run "diagnostics_off" {
  command = plan

  variables {
    enable_monitoring = false
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring must omit the diagnostic setting and workspace."
  }
}
