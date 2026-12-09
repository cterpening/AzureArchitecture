mock_provider "time" {}
mock_provider "azapi" {}
mock_provider "azurerm" {}

mock_provider "random" {}

variables {
  project_name = "audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      module.site_main.resource.body.properties.siteConfig.linuxFxVersion == "NODE|24-lts"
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
      module.site_main.resource.body.properties.siteConfig.linuxFxVersion == "NODE|24-lts"
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
