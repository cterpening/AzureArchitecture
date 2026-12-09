mock_provider "azurerm" {}
mock_provider "random" {}

variables { project_name = "streams" }

override_resource {
  target          = azurerm_eventhub_namespace.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example/providers/Microsoft.EventHub/namespaces/example-events"
  }
}

run "namespace_and_diagnostics" {
  command = plan

  assert {
    condition = (
      azurerm_eventhub.input.namespace_id == azurerm_eventhub_namespace.main.id &&
      azurerm_eventhub.input.partition_count == 4 && azurerm_eventhub.input.message_retention == 1 &&
      one(azurerm_monitor_diagnostic_setting.asa_diag[0].enabled_metric).category == "AllMetrics" &&
      toset([for entry in azurerm_monitor_diagnostic_setting.asa_diag[0].enabled_log : entry.category]) == toset(["Authoring", "Execution"]) &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The stream input must retain its namespace, four partitions and one-day retention, and the job must export its configured logs and metrics."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.asa_diag) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring must omit the job diagnostics and workspace."
  }
}
