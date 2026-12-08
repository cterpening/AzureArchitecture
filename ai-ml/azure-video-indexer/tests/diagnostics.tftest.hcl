mock_provider "azurerm" {}

override_resource {
  target          = azurerm_resource_group.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit" }
}
override_resource {
  target          = azurerm_log_analytics_workspace.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit/providers/Microsoft.OperationalInsights/workspaces/audit" }
}

run "diagnostics_on" {
  command = plan
  variables { log_retention_days = 60 }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 60 &&
      azurerm_monitor_diagnostic_setting.main[0].log_analytics_workspace_id == azurerm_log_analytics_workspace.main[0].id
    )
    error_message = "Send Video Indexer logs to the workspace with the configured retention."
  }
  assert {
    condition = (
      azurerm_monitor_diagnostic_setting.main[0].target_resource_id == format("%s/providers/Microsoft.VideoIndexer/accounts/%s",
        azurerm_resource_group.main.id,
        one([for item in jsondecode(azurerm_resource_group_template_deployment.video_indexer.template_content).resources : item.name if item.type == "Microsoft.VideoIndexer/accounts"])
      ) &&
      toset([for item in azurerm_monitor_diagnostic_setting.main[0].enabled_log : item.category]) == toset(["Audit", "IndexingLogs"]) &&
      length(azurerm_monitor_diagnostic_setting.main[0].metric) == 0
    )
    error_message = "Route both supported log categories from the deployed Video Indexer account."
  }
}

run "diagnostics_off" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Opting out of monitoring must omit the workspace and diagnostic setting."
  }
}
