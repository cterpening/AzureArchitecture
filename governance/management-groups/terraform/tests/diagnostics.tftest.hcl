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
      setting.body.properties.workspaceId == azurerm_log_analytics_workspace.main[0].id &&
      toset([for log in setting.body.properties.logs : log.category if log.enabled]) == toset(["Administrative", "Policy"])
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

run "visualizer_opt_out" {
  command = plan
  assert {
    condition = (
      length(azurerm_user_assigned_identity.visualizer) == 0 &&
      length(azurerm_federated_identity_credential.visualizer) == 0 &&
      length(azurerm_role_assignment.visualizer) == 0 &&
      output.visualizer_client_id == null
    )
    error_message = "Reporting must be opt-in."
  }
}

run "visualizer_reader" {
  command = plan
  variables {
    enable_monitoring = false
    governance_visualizer = {
      repository          = "example/private-governance"
      resource_group_name = "rg-report-identity"
    }
  }
  override_resource {
    target          = azurerm_user_assigned_identity.visualizer
    override_during = plan
    values = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-report-identity/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-mg-contoso-workloads-govviz"
      principal_id = "00000000-0000-0000-0000-000000000002"
      client_id    = "00000000-0000-0000-0000-000000000003"
    }
  }
  assert {
    condition = (
      azurerm_federated_identity_credential.visualizer[0].name == "github-governance-report" &&
      azurerm_federated_identity_credential.visualizer[0].user_assigned_identity_id == azurerm_user_assigned_identity.visualizer[0].id &&
      azurerm_user_assigned_identity.visualizer[0].resource_group_name == var.governance_visualizer.resource_group_name &&
      output.visualizer_client_id == azurerm_user_assigned_identity.visualizer[0].client_id &&
      azurerm_federated_identity_credential.visualizer[0].subject == "repo:example/private-governance:environment:governance-report" &&
      azurerm_federated_identity_credential.visualizer[0].issuer == "https://token.actions.githubusercontent.com" &&
      one(azurerm_federated_identity_credential.visualizer[0].audience) == "api://AzureADTokenExchange" &&
      azurerm_role_assignment.visualizer[0].scope == "/providers/Microsoft.Management/managementGroups/mg-contoso-workloads" &&
      azurerm_role_assignment.visualizer[0].role_definition_name == "Reader" &&
      azurerm_role_assignment.visualizer[0].principal_id == azurerm_user_assigned_identity.visualizer[0].principal_id
    )
    error_message = "Bind the private repository environment to a Workloads-only Reader."
  }
}

run "visualizer_invalid_repository" {
  command = plan
  variables {
    governance_visualizer = { repository = "*", resource_group_name = "rg-report-identity" }
  }
  expect_failures = [var.governance_visualizer]
}
