mock_provider "azapi" {}
mock_provider "azurerm" {}

override_resource {
  target          = azurerm_log_analytics_workspace.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit/providers/Microsoft.OperationalInsights/workspaces/audit" }
}

override_resource {
  target          = azurerm_management_group.platform
  override_during = plan
  values          = { id = "/providers/Microsoft.Management/managementGroups/mg-contoso-platform" }
}

override_resource {
  target          = azurerm_management_group.workloads
  override_during = plan
  values          = { id = "/providers/Microsoft.Management/managementGroups/mg-contoso-workloads" }
}

override_resource {
  target          = azurerm_management_group.sandbox
  override_during = plan
  values          = { id = "/providers/Microsoft.Management/managementGroups/mg-contoso-sandbox" }
}

override_resource {
  target          = azurerm_management_group.decommissioned
  override_during = plan
  values          = { id = "/providers/Microsoft.Management/managementGroups/mg-contoso-decommissioned" }
}

run "management_group_activity_logs" {
  command = plan
  variables { log_retention_days = 60 }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 && azurerm_log_analytics_workspace.main[0].retention_in_days == 60 &&
      toset(keys(azapi_resource.activity_logs)) == toset(["platform", "workloads", "sandbox", "decommissioned"])
    )
    error_message = "Enable activity logs on the four starter groups with the configured workspace retention."
  }
  assert {
    condition = alltrue([for group, setting in azapi_resource.activity_logs :
      setting.type == "Microsoft.Insights/diagnosticSettings@2020-01-01-preview" &&
      setting.parent_id == "/providers/Microsoft.Management/managementGroups/mg-contoso-${group}" &&
      jsondecode(setting.body).properties.workspaceId == azurerm_log_analytics_workspace.main[0].id &&
      toset([for log in jsondecode(setting.body).properties.logs : log.category if log.enabled]) == toset(["Administrative", "Policy"])
    ])
    error_message = "Each child must export Administrative and Policy events to the workspace using the management group API."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azapi_resource.activity_logs) == 0
    error_message = "Opting out of monitoring must omit all diagnostic settings and the workspace."
  }
}
