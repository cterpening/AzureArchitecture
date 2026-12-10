mock_provider "azurerm" {
  override_during = plan
  mock_data "azurerm_resource_group" {
    defaults = {
      id       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-pilot"
      location = "eastus2"
    }
  }
  mock_data "azurerm_subscription" {
    defaults = { id = "/subscriptions/11111111-1111-1111-1111-111111111111" }
  }
  mock_resource "azurerm_policy_definition" {
    defaults = { id = "/subscriptions/11111111-1111-1111-1111-111111111111/providers/Microsoft.Authorization/policyDefinitions/require-tags" }
  }
  mock_resource "azurerm_resource_group_policy_assignment" {
    defaults = {
      identity = { principal_id = "22222222-2222-2222-2222-222222222222" }
    }
  }
}

run "off_by_default" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_policy_assignment.tag_inheritance) == 0 && length(azurerm_role_assignment.tag_contributor) == 0 && length(data.azurerm_resource_group.tag_target) == 0
    error_message = "The default must leave existing groups untouched."
  }
}

run "target_defaults_to_audit" {
  command = plan
  variables { tag_inheritance = { resource_group_name = "rg-pilot", tag_name = "CostCenter" } }
  assert {
    condition = (
      azurerm_resource_group_policy_assignment.tag_inheritance[0].resource_group_id == data.azurerm_resource_group.tag_target[0].id &&
      azurerm_resource_group_policy_assignment.tag_inheritance[0].policy_definition_id == "/providers/Microsoft.Authorization/policyDefinitions/ea3f2387-9b95-492a-a190-fcdc54f7b070" &&
      jsondecode(azurerm_resource_group_policy_assignment.tag_inheritance[0].parameters).tagName.value == "CostCenter" &&
      !azurerm_resource_group_policy_assignment.tag_inheritance[0].enforce &&
      length(azurerm_role_assignment.tag_contributor) == 0
    )
    error_message = "The target group must get the missing-tag policy in non-enforcing mode without a role grant."
  }
}

run "explicit_enforcement" {
  command = plan
  variables { tag_inheritance = { resource_group_name = "rg-pilot", tag_name = "Owner", mode = "enforce" } }
  assert {
    condition = (
      azurerm_resource_group_policy_assignment.tag_inheritance[0].enforce &&
      jsondecode(azurerm_resource_group_policy_assignment.tag_inheritance[0].parameters).tagName.value == "Owner" &&
      azurerm_role_assignment.tag_contributor[0].scope == data.azurerm_resource_group.tag_target[0].id &&
      azurerm_role_assignment.tag_contributor[0].principal_id == azurerm_resource_group_policy_assignment.tag_inheritance[0].identity[0].principal_id &&
      azurerm_role_assignment.tag_contributor[0].role_definition_id == "/subscriptions/11111111-1111-1111-1111-111111111111/providers/Microsoft.Authorization/roleDefinitions/4a9ae827-6dc8-4573-8ac7-8239d42aa03f"
    )
    error_message = "The assignment identity must receive Tag Contributor at exactly the target resource group."
  }
}

run "reject_subscription_scope" {
  command = plan
  variables { tag_inheritance = { resource_group_name = "/subscriptions/11111111-1111-1111-1111-111111111111", tag_name = "CostCenter" } }
  expect_failures = [var.tag_inheritance]
}
