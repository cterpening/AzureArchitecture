mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", tenant_id = "00000000-0000-0000-0000-000000000002" }
  }
  mock_data "azurerm_automation_account" {
    defaults = { identity = [{ type = "SystemAssigned", principal_id = "00000000-0000-0000-0000-000000000007", tenant_id = "00000000-0000-0000-0000-000000000002" }] }
  }
}
mock_provider "azapi" {}

variables {
  prefix              = "casepilot"
  location            = "eastus2"
  resource_group_name = "rg-avm-test"
  storage_name        = "casepilotstorage"
  workspace_name      = "pilot-sentinel"
  automation_name     = "pilot-runbooks"
  principals          = { subject = "00000000-0000-0000-0000-000000000003", approvers = "00000000-0000-0000-0000-000000000004", application = "00000000-0000-0000-0000-000000000005", sentinel = "00000000-0000-0000-0000-000000000006" }
  owner               = "security-operations"
  cost_center         = "CC-100"
  environment         = "dev"
}
run "observe_until_enabled" {
  command = plan
  assert {
    condition     = azapi_resource.connection.body.properties.parameterValueType == "Alternative" && endswith(azapi_resource.connection.body.properties.api.id, "/managedApis/azuresentinel")
    error_message = "Bind the specific managed-identity Sentinel connector."
  }
  assert {
    condition     = !azapi_resource.automation_rule.body.properties.triggeringLogic.isEnabled && azapi_resource.automation_rule.parent_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.OperationalInsights/workspaces/pilot-sentinel" && length(azurerm_role_assignment.pilot) == 9
    error_message = "Keep incident processing in the selected workspace and make automatic triggering opt-in."
  }
  assert {
    condition     = azurerm_role_assignment.pilot["approve"].principal_type == "Group" && azurerm_role_assignment.pilot["approve"].principal_id == var.principals.approvers && azurerm_role_assignment.pilot["check_access"].principal_id == var.principals.application && endswith(azurerm_role_assignment.pilot["check_access"].role_definition_id, "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1")
    error_message = "Only the approver group may submit decisions and the workload only reads blocks."
  }
  assert {
    condition     = azapi_resource.runbook.body.properties.publishContentLink.contentHash.value == base64sha256(replace(file("../Respond-PilotIncident.ps1"), "\r\n", "\n")) && azapi_resource.runtime.body.properties.runtime.version == "7.4"
    error_message = "Publish the exact version of the tested PowerShell runbook."
  }
}
run "enable_title_trigger" {
  command = plan
  variables { enable_rule = true }
  assert {
    condition     = azapi_resource.automation_rule.body.properties.triggeringLogic.isEnabled && azapi_resource.automation_rule.body.properties.triggeringLogic.conditions[0].conditionProperties.propertyValues[0] == "Approved pilot access drill" && azapi_resource.automation_rule.body.properties.actions[0].actionType == "RunPlaybook"
    error_message = "Only the scoped title may trigger the installed playbook."
  }
}
run "reject_shared_approver_identity" {
  command = plan
  variables { principals = { subject = "00000000-0000-0000-0000-000000000003", approvers = "00000000-0000-0000-0000-000000000003", application = "00000000-0000-0000-0000-000000000005", sentinel = "00000000-0000-0000-0000-000000000006" } }
  expect_failures = [var.principals]
}
