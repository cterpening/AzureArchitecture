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
  project_name = "audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      azurerm_linux_web_app.main.site_config[0].application_stack[0].node_version == "24-lts" &&
      !contains(keys(azurerm_linux_web_app.main.app_settings), "WEBSITE_NODE_DEFAULT_VERSION")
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
  variables { enable_monitoring = false }

  assert {
    condition = (
      azurerm_linux_web_app.main.site_config[0].application_stack[0].node_version == "24-lts" &&
      !contains(keys(azurerm_linux_web_app.main.app_settings), "WEBSITE_NODE_DEFAULT_VERSION")
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
