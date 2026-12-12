mock_provider "azuread" {}
variables {
  pilot_group_id     = "00000000-0000-0000-0000-000000000001"
  emergency_group_id = "00000000-0000-0000-0000-000000000002"
}
run "review_policy_scope" {
  command = plan
  assert {
    condition = alltrue([for policy in azuread_conditional_access_policy.exchange :
      policy.state == "enabledForReportingButNotEnforced" &&
      contains(policy.conditions[0].users[0].included_groups, var.pilot_group_id) &&
      contains(policy.conditions[0].users[0].excluded_groups, var.emergency_group_id) &&
      toset(policy.conditions[0].applications[0].included_applications) == toset(["00000002-0000-0ff1-ce00-000000000000"])
    ])
    error_message = "Each pilot policy must target only Exchange and exclude emergency access."
  }
  assert {
    condition     = toset(azuread_conditional_access_policy.exchange["mobile"].grant_controls[0].built_in_controls) == toset(["mfa", "compliantDevice"]) && toset(azuread_conditional_access_policy.exchange["mobile"].conditions[0].platforms[0].included_platforms) == toset(["iOS", "android"]) && toset(azuread_conditional_access_policy.exchange["web"].conditions[0].client_app_types) == toset(["browser"]) && toset(azuread_conditional_access_policy.exchange["modern"].conditions[0].client_app_types) == toset(["mobileAppsAndDesktopClients"]) && toset(azuread_conditional_access_policy.exchange["legacy"].grant_controls[0].built_in_controls) == toset(["block"])
    error_message = "Check the Outlook client, browser, legacy and mobile restrictions."
  }
}
run "approved_pilot_enforcement" {
  command = plan
  variables { enforce = true }
  assert {
    condition     = alltrue([for policy in azuread_conditional_access_policy.exchange : policy.state == "enabled"])
    error_message = "Pilot enforcement must enable all four policies."
  }
}
run "overlapping_groups_rejected" {
  command = plan
  variables { emergency_group_id = "00000000-0000-0000-0000-000000000001" }
  expect_failures = [var.emergency_group_id]
}
