mock_provider "azapi" {}

override_data {
  target          = data.azapi_resource.existing_profile
  override_during = plan
  values          = { output = { properties = { originResponseTimeoutSeconds = 90 } } }
}
mock_provider "random" {}
mock_provider "azurerm" {
  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-cdn-blob-static-site-dev" }
  }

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

run "default_monitoring" {
  command = plan

  assert {
    condition     = module.cdn_cdn.resource.body.properties.originResponseTimeoutSeconds == 90
    error_message = "The profile must keep its existing origin response timeout."
  }
  assert {
    condition     = module.cdn_cdn.resource.body.sku.name == "Standard_Microsoft"
    error_message = "The published module must preserve the configured workload setting."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
