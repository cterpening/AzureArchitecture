mock_provider "time" {}
mock_provider "azapi" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}
mock_provider "random" {}

variables {
  project_name    = "appzone"
  resource_suffix = "abc123"
}

override_resource {
  # Terraform 1.11+ can provide the subnet ID while planning, so the app's wiring is testable.
  target          = azurerm_subnet.app
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-app" }
}

run "default_https_and_vnet_integration" {
  command = plan

  assert {
    condition     = azurerm_service_plan.main.sku_name == "P1v3" && azurerm_service_plan.main.os_type == "Linux" && module.site_main.resource.body.properties.httpsOnly
    error_message = "The default plan must be Linux P1v3 with an HTTPS-only app."
  }

  assert {
    condition     = module.site_main.resource.body.properties.siteConfig.linuxFxVersion == "NODE|24-lts"
    error_message = "The Linux web app must run Node.js 24 LTS."
  }

  assert {
    condition     = module.site_main.resource.body.properties.virtualNetworkSubnetId == azurerm_subnet.app.id && azurerm_subnet.app.delegation[0].service_delegation[0].name == "Microsoft.Web/serverFarms"
    error_message = "The app must integrate with its delegated subnet."
  }

  assert {
    condition     = length(azurerm_application_insights.main) == 1 && length(azurerm_monitor_diagnostic_setting.app) == 1
    error_message = "Default monitoring must include Application Insights and the diagnostic setting."
  }
}

run "without_monitoring_keeps_identity" {
  command = plan
  variables {
    enable_monitoring = false
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_application_insights.main) == 0 && length(azurerm_monitor_diagnostic_setting.app) == 0
    error_message = "Opt-out must remove monitoring resources."
  }

  assert {
    condition     = module.site_main.resource.identity[0].type == "UserAssigned" && azurerm_role_assignment.identity_kv.role_definition_name == "Key Vault Secrets User" && contains(keys(local.site_main_app_settings), "AZURE_CLIENT_ID") && !contains(keys(local.site_main_app_settings), "APPLICATIONINSIGHTS_CONNECTION_STRING")
    error_message = "Monitoring opt-out must retain app identity and Key Vault access without an Insights setting."
  }
}
