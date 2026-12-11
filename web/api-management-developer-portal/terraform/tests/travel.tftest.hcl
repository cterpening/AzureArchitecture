mock_provider "azurerm" {}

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
