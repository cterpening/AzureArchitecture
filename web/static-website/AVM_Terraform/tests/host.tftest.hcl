mock_provider "azapi" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "11111111-1111-1111-1111-111111111111"
      object_id = "22222222-2222-2222-2222-222222222222"
    }
  }
}
mock_provider "random" {}

run "default_host" {
  command = plan

  assert {
    condition = (
      module.site_main.resource.sku_tier == "Free" &&
      module.site_main.resource.sku_size == "Free" &&
      module.site_main.resource.location == "eastus2" &&
      length(azurerm_static_web_app_custom_domain.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 1 &&
      length(azurerm_application_insights.main) == 1 &&
      toset([for log in azurerm_monitor_diagnostic_setting.site[0].enabled_log : log.category]) == toset(["StaticSiteDiagnosticLogs", "StaticSiteHttpLogs"]) &&
      azurerm_user_assigned_identity.main.tags["Workload"] == "StaticWebsite"
    )
    error_message = "Unexpected default host, monitoring, or identity configuration."
  }
}

run "standard_host_with_domain_and_no_monitoring" {
  command = plan

  variables {
    sku_size          = "Standard"
    sku_tier          = "Standard"
    custom_domain     = "www.example.com"
    enable_monitoring = false
  }

  assert {
    condition = (
      module.site_main.resource.sku_tier == "Standard" &&
      azurerm_static_web_app_custom_domain.main[0].domain_name == "www.example.com" &&
      azurerm_static_web_app_custom_domain.main[0].validation_type == "cname-delegation" &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.site) == 0 &&
      length(azurerm_application_insights.main) == 0 &&
      output.application_insights_connection_string == null &&
      azurerm_user_assigned_identity.main.name == "id-static-website"
    )
    error_message = "Monitoring off should keep the host, identity, and requested domain while omitting both telemetry resources."
  }
}

run "workspace_only" {
  command = plan

  variables {
    enable_application_insights = false
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      length(azurerm_application_insights.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.site) == 1 &&
      output.application_insights_instrumentation_key == null
    )
    error_message = "Turning off Application Insights should leave the workspace."
  }
}
