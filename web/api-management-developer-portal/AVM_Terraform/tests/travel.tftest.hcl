mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "time" {}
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

run "default_portal" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.travel) == 0
    error_message = "A portal without a legacy target must omit the booking API."
  }
}

run "versioned_booking" {
  command = plan
  variables {
    travel_booking = jsondecode(file("../travel/config.example.json"))
  }
  assert {
    condition = (
      azurerm_resource_group_template_deployment.travel[0].deployment_mode == "Incremental" &&
      jsondecode(azurerm_resource_group_template_deployment.travel[0].template_content).resources[1].properties.apiVersion == "v1" &&
      jsondecode(azurerm_resource_group_template_deployment.travel[0].parameters_content).config.value == var.travel_booking
    )
    error_message = "Publish the v1 segment and the configured backend without a secret in the template."
  }
}
