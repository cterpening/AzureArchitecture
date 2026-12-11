mock_provider "azurerm" {
  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-tierdemo" }
  }
  mock_resource "azurerm_user_assigned_identity" {
    override_during = plan
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-tierdemo/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test"
      client_id    = "00000000-0000-0000-0000-000000000011"
      principal_id = "00000000-0000-0000-0000-000000000021"
    }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-tierdemo/providers/Microsoft.OperationalInsights/workspaces/tierdemo-logs" }
  }
}

variables { profile = jsondecode(file("../profile.example.json")) }

run "standalone_tiers" {
  command = plan
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.workload) == 1 &&
      length(keys(jsondecode(azurerm_resource_group_template_deployment.tiers.parameters_content).platform.value)) == 0 &&
      length(azurerm_role_assignment.read_certificate) == 3 &&
      azurerm_role_assignment.read_certificate["front"].scope == "${var.profile.tlsVaultId}/secrets/web" &&
      azurerm_role_assignment.read_certificate["api"].scope == "${var.profile.tlsVaultId}/secrets/api"
    )
    error_message = "The standalone tiers need a local logging destination and independent certificate roles."
  }
}

run "platform_hub" {
  command = plan
  variables { platform = jsondecode(file("../platform.example.json")) }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.workload) == 0 &&
      jsondecode(azurerm_resource_group_template_deployment.tiers.parameters_content).platform.value.hubId == var.platform.hubId &&
      azurerm_monitor_diagnostic_setting.gateway.log_analytics_workspace_id == var.platform.sharedWorkspaceId
    )
    error_message = "The workload subscription must send logs and forwarded traffic to the nominated platform."
  }
}

run "reject_single_zone" {
  command = plan
  variables { profile = merge(jsondecode(file("../profile.example.json")), { zones = ["1", "1"] }) }
  expect_failures = [var.profile]
}
run "reject_unversioned_image" {
  command = plan
  variables { profile = merge(jsondecode(file("../profile.example.json")), { frontImage = "latest" }) }
  expect_failures = [var.profile]
}
