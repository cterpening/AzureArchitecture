mock_provider "azapi" {}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/payroll-pilot"
}
run "audit_benchmark" {
  command = plan
  assert {
    condition     = length(azapi_resource.benchmark) == 7 && alltrue([for a in azapi_resource.benchmark : a.body.properties.enforcementMode == "DoNotEnforce" && a.parent_id == var.resource_group_id && a.body.properties.definitionVersion != ""])
    error_message = "Each benchmark family requires a pinned assignment in observation mode on the pilot workload."
  }
  assert {
    condition     = azapi_resource.benchmark["owner"].body.properties.parameters.tagName.value == "Owner" && azapi_resource.benchmark["transport"].body.properties.parameters.minimumTlsVersion.value == "TLS1_2"
    error_message = "Check the owner-tag and storage TLS settings."
  }
}
run "subscription_scope_rejected" {
  command = plan
  variables { resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  expect_failures = [var.resource_group_id]
}

run "enforce_storage_controls" {
  command = plan
  variables { enforce_storage = true }
  assert {
    condition     = toset([for key, a in azapi_resource.benchmark : key if a.body.properties.enforcementMode == "Default" && try(a.body.properties.parameters.effect.value, "") == "Deny"]) == toset(["identity", "network"])
    error_message = "Only the two reviewed storage properties may be enforced."
  }
}
