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

mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "abc123" }
  }
}

variables {
  shared_key = "4eQuw7T1YKA8JZm9_SDumoeiF99rvMb0Aa9!"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = module.gateway_vpn.virtual_network_gateway.name == "vpngw-${local.name_prefix}"
    error_message = "The published module must preserve the configured workload setting."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}

run "expressroute_enabled" {
  command = plan
  variables { enable_expressroute = true }

  assert {
    condition     = length(module.gateway_er) == 1
    error_message = "Enabling ExpressRoute must provision its gateway alongside the VPN gateway."
  }
}
