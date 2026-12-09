mock_provider "azurerm" {}
mock_provider "azapi" {}

override_resource {
  target          = azurerm_subscription.new
  override_during = plan
  values = {
    subscription_id = "11111111-1111-4111-8111-111111111111"
  }
}

override_resource {
  target          = azapi_resource.application
  override_during = plan
  values = {
    id = "/subscriptions/11111111-1111-4111-8111-111111111111/resourceGroups/rg-planned-app"
  }
}

run "approved_request" {
  command = plan
  assert {
    condition = (
      length(azurerm_subscription.new) == (var.request.mode == "create" ? 1 : 0) &&
      local.subscription_guid == (var.request.mode == "create" ? "11111111-1111-4111-8111-111111111111" : var.request.subscriptionId) &&
      alltrue([for sub in azurerm_subscription.new : sub.alias == var.request.alias && sub.billing_scope_id == var.request.billingScope])
    )
    error_message = "Only approved create requests can create a billing alias."
  }
  assert {
    condition = (
      azurerm_management_group_subscription_association.placement.management_group_id == "/providers/Microsoft.Management/managementGroups/${var.request.managementGroup}" &&
      azurerm_management_group_subscription_association.placement.subscription_id == local.subscription_id &&
      azapi_resource_action.tags.resource_id == "${local.subscription_id}/providers/Microsoft.Resources/tags/default" &&
      azapi_resource_action.tags.method == "PATCH" && jsondecode(azapi_resource_action.tags.body).operation == "Merge" &&
      jsondecode(azapi_resource_action.tags.body).properties.tags.CostCenter == var.request.tags.CostCenter &&
      azurerm_consumption_budget_subscription.baseline.subscription_id == local.subscription_id &&
      azurerm_consumption_budget_subscription.baseline.amount == var.request.budgetAmount &&
      one(azurerm_consumption_budget_subscription.baseline.notification).threshold == 80 &&
      contains(one(azurerm_consumption_budget_subscription.baseline.notification).contact_emails, var.request.budgetEmail)
    )
    error_message = "The target must receive placement, merged tags and a monthly cost alert."
  }
  assert {
    condition = (
      azapi_resource.application.parent_id == local.subscription_id &&
      azapi_resource.application.name == "rg-${var.request.alias}-app" &&
      azurerm_role_assignment.application.scope == azapi_resource.application.id &&
      azurerm_role_assignment.application.principal_type == "Group" &&
      azurerm_role_assignment.application.principal_id == var.request.appGroupId &&
      azurerm_role_assignment.application.role_definition_name == "Contributor"
    )
    error_message = "Limit the workload group to Contributor on its own application resource group."
  }
}
