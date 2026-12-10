mock_provider "azapi" {}
mock_provider "random" {}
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

run "default_app_pair" {
  command = plan
  assert {
    condition     = length(azurerm_linux_web_app.primary) == 1 && length(azurerm_linux_web_app.secondary) == 1 && length(azurerm_traffic_manager_azure_endpoint.primary.custom_header) == 0 && azurerm_service_plan.primary[0].sku_name == "B1" && azurerm_service_plan.secondary[0].sku_name == "B1"
    error_message = "Default callers keep their two App Services and probe configuration."
  }
}

run "standard_app_endpoints" {
  command = plan
  variables { app_service_sku = "S1" }
  assert {
    condition     = azurerm_service_plan.primary[0].sku_name == "S1" && azurerm_service_plan.secondary[0].sku_name == "S1" && length(azurerm_linux_web_app.primary) == 1 && length(azurerm_linux_web_app.secondary) == 1
    error_message = "Both regional App Service plans must support native Traffic Manager endpoints when Standard is selected."
  }
}

run "existing_gateways" {
  command = plan
  variables {
    gateway_origins = {
      primary_public_ip_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/east/providers/Microsoft.Network/publicIPAddresses/east-pip"
      secondary_public_ip_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/west/providers/Microsoft.Network/publicIPAddresses/west-pip"
      listener_host          = "shop.example.org"
      probe_path             = "/ready"
      probe_port             = 8443
      dns_ttl                = 45
    }
  }
  assert {
    condition = (
      length(azurerm_service_plan.primary) + length(azurerm_service_plan.secondary) + length(azurerm_linux_web_app.primary) + length(azurerm_linux_web_app.secondary) == 0 &&
      azurerm_traffic_manager_azure_endpoint.primary.target_resource_id == var.gateway_origins.primary_public_ip_id &&
      azurerm_traffic_manager_azure_endpoint.secondary.target_resource_id == var.gateway_origins.secondary_public_ip_id &&
      azurerm_traffic_manager_azure_endpoint.primary.priority == 1 && azurerm_traffic_manager_azure_endpoint.secondary.priority == 2 &&
      one(azurerm_traffic_manager_azure_endpoint.primary.custom_header).name == "Host" &&
      one(azurerm_traffic_manager_azure_endpoint.secondary.custom_header).value == var.gateway_origins.listener_host
    )
    error_message = "The gateway mode must target both existing public IPs and probe their listener."
  }
}

run "reject_duplicate_gateways" {
  command = plan
  variables {
    gateway_origins = {
      primary_public_ip_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/east/providers/Microsoft.Network/publicIPAddresses/east-pip"
      secondary_public_ip_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/east/providers/Microsoft.Network/publicIPAddresses/east-pip"
      listener_host          = "shop.example.org"
    }
  }
  expect_failures = [var.gateway_origins]
}
