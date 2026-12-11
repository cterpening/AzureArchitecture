mock_provider "azapi" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
  mock_data "azurerm_subscription" {
    defaults = {
      id              = "/subscriptions/00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
  mock_data "azurerm_policy_set_definition" {
    defaults = { id = "/providers/Microsoft.Authorization/policySetDefinitions/test" }
  }
}

mock_provider "random" {}

variables {
  project_name    = "audit"
  resource_suffix = "test01"
}

run "default_broker" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.enterprise_orders) == 0
    error_message = "Order fulfilment requires a configured backend and gateway."
  }
}

run "enterprise_orders" {
  command = plan
  variables {
    enterprise_orders = jsondecode(file("../enterprise-orders/config.example.json"))
  }
  assert {
    condition = (
      azurerm_resource_group_template_deployment.enterprise_orders[0].deployment_mode == "Incremental" &&
      jsondecode(azurerm_resource_group_template_deployment.enterprise_orders[0].parameters_content).namespaceName.value == "sb-audit-dev-test01" &&
      jsondecode(azurerm_resource_group_template_deployment.enterprise_orders[0].parameters_content).workflow.value.actions.When_locked.actions.Process_order.actions.Complete_order.runAfter.Publish_completion == ["Succeeded"]
    )
    error_message = "Deploy the gateway and only settle an order after the completion event is accepted."
  }
}
