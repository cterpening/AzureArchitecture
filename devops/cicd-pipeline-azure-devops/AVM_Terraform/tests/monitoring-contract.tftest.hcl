mock_provider "time" {}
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
}

mock_provider "random" {}

variables {
  environment        = "dev"
  project_name       = "audit"
  sql_admin_password = format("Mock!%s", sha256("offline-test"))
}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      module.web_main.resource.body.properties.siteConfig.linuxFxVersion == "DOTNETCORE|10.0" &&
      alltrue([for slot in azurerm_linux_web_app_slot.staging : slot.site_config[0].application_stack[0].dotnet_version == "10.0"]) &&
      length(azurerm_linux_web_app_slot.staging) == (var.enable_deployment_slots ? 1 : 0)
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables {
    enable_monitoring       = false
    enable_deployment_slots = false
  }

  assert {
    condition = (
      module.web_main.resource.body.properties.siteConfig.linuxFxVersion == "DOTNETCORE|10.0" &&
      alltrue([for slot in azurerm_linux_web_app_slot.staging : slot.site_config[0].application_stack[0].dotnet_version == "10.0"]) &&
      length(azurerm_linux_web_app_slot.staging) == (var.enable_deployment_slots ? 1 : 0)
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
