mock_provider "azurerm" {
  mock_data "azurerm_subscription" {
    defaults = {
      id              = "/subscriptions/00000000-0000-0000-0000-000000000001"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-pim-conditional-access-dev"
    }
  }
  mock_resource "azurerm_policy_definition" {
    override_during = plan
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/providers/Microsoft.Authorization/policyDefinitions/require-environment-tag-test42"
    }
  }
}
mock_provider "azuread" {}
mock_provider "random" {}

override_resource {
  target          = azuread_group.readonly_users
  override_during = plan
  values          = { object_id = "00000000-0000-0000-0000-000000000002" }
}

variables {
  project_name    = "directory"
  resource_suffix = "test42"
}

run "directory_groups_and_reader" {
  command = plan
  assert {
    condition = (
      azurerm_resource_group_policy_assignment.environment_tag.resource_group_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-pim-conditional-access-dev" &&
      azurerm_resource_group_policy_assignment.environment_tag.name == "require-env-tag-test42" &&
      azurerm_resource_group_policy_assignment.environment_tag.policy_definition_id == azurerm_policy_definition.require_environment_tag.id &&
      azurerm_policy_definition.require_environment_tag.mode == "Indexed" &&
      jsondecode(azurerm_policy_definition.require_environment_tag.policy_rule) == {
        if   = { field = "tags['Environment']", exists = "false" }
        then = { effect = "Deny" }
      }
    )
    error_message = "Deny missing Environment tags only on indexed resources inside this starter's resource group."
  }
  assert {
    condition = (
      azuread_group.privileged_admins.security_enabled &&
      azuread_group.privileged_admins.display_name == "grp-directory-privileged-admins" &&
      azuread_group.readonly_users.security_enabled &&
      azuread_group.readonly_users.display_name == "grp-directory-readonly-users" &&
      azurerm_role_assignment.readonly_reader.principal_id == azuread_group.readonly_users.object_id &&
      azurerm_role_assignment.readonly_reader.role_definition_name == "Reader" &&
      azurerm_role_assignment.readonly_reader.scope == azurerm_resource_group.main.id &&
      length(azurerm_monitor_diagnostic_setting.subscription_diag) == 1
    )
    error_message = "Preserve both security groups and limit the read-only group's Reader grant to the workload resource group."
  }
}

run "monitoring_off" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.subscription_diag) == 0
    error_message = "Disabling monitoring must omit the optional workspace and subscription export."
  }
}

run "aws_pilot_role" {
  command = plan
  variables { aws_federation = { application_id = "00000000-0000-0000-0000-000000000002", assigned_user_id = "00000000-0000-0000-0000-000000000003", excluded_user_id = "00000000-0000-0000-0000-000000000004", aws_account_id = "111122223333" } }
  override_data {
    target = data.azuread_service_principal.aws[0]
    values = { object_id = "00000000-0000-0000-0000-000000000007", app_role_assignment_required = true, preferred_single_sign_on_mode = "saml", app_roles = [{ allowed_member_types = ["User"], description = "Pilot", display_name = "Pilot", enabled = true, id = "00000000-0000-0000-0000-000000000008", value = "arn:aws:iam::111122223333:role/EntraFederationWitness,arn:aws:iam::111122223333:saml-provider/EntraPilot" }] }
  }
  assert {
    condition     = azuread_app_role_assignment.aws_pilot[0].app_role_id == "00000000-0000-0000-0000-000000000008" && azuread_app_role_assignment.aws_pilot[0].principal_object_id == var.aws_federation.assigned_user_id && azuread_app_role_assignment.aws_pilot[0].resource_object_id == "00000000-0000-0000-0000-000000000007"
    error_message = "Only the assigned pilot user receives the matching AWS role."
  }
}
run "aws_open_signin" {
  command = plan
  variables { aws_federation = { application_id = "00000000-0000-0000-0000-000000000002", assigned_user_id = "00000000-0000-0000-0000-000000000003", excluded_user_id = "00000000-0000-0000-0000-000000000004", aws_account_id = "111122223333" } }
  override_data {
    target = data.azuread_service_principal.aws[0]
    values = { object_id = "00000000-0000-0000-0000-000000000007", app_role_assignment_required = false, preferred_single_sign_on_mode = "saml", app_roles = [{ allowed_member_types = ["User"], description = "Pilot", display_name = "Pilot", enabled = true, id = "00000000-0000-0000-0000-000000000008", value = "arn:aws:iam::111122223333:role/EntraFederationWitness,arn:aws:iam::111122223333:saml-provider/EntraPilot" }] }
  }
  expect_failures = [azuread_app_role_assignment.aws_pilot]
}
run "aws_wrong_account_role" {
  command = plan
  variables { aws_federation = { application_id = "00000000-0000-0000-0000-000000000002", assigned_user_id = "00000000-0000-0000-0000-000000000003", excluded_user_id = "00000000-0000-0000-0000-000000000004", aws_account_id = "111122223333" } }
  override_data {
    target = data.azuread_service_principal.aws[0]
    values = { object_id = "00000000-0000-0000-0000-000000000007", app_role_assignment_required = true, preferred_single_sign_on_mode = "saml", app_roles = [{ allowed_member_types = ["User"], description = "Pilot", display_name = "Pilot", enabled = true, id = "00000000-0000-0000-0000-000000000008", value = "arn:aws:iam::333322221111:role/EntraFederationWitness,arn:aws:iam::333322221111:saml-provider/EntraPilot" }] }
  }
  expect_failures = [azuread_app_role_assignment.aws_pilot]
}
