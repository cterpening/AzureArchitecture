mock_provider "azapi" {}
mock_provider "modtm" {}
mock_provider "time" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "11111111-1111-1111-1111-111111111111"
      object_id = "22222222-2222-2222-2222-222222222222"
    }
  }
}

mock_provider "random" {}

variables {
  sql_aad_admin_login     = "test-admin"
  sql_aad_admin_object_id = "33333333-3333-3333-3333-333333333333"
}

run "default_regional_routing" {
  command = plan

  assert {
    condition     = length(azurerm_key_vault_access_policy.deployer) == 2 && alltrue([for policy in azurerm_key_vault_access_policy.deployer : contains(policy.secret_permissions, "Set")])
    error_message = "The deploying principal needs its own secret-write policy."
  }

  assert {
    condition = (
      azurerm_traffic_manager_profile.main.traffic_routing_method == "Priority" &&
      azurerm_traffic_manager_profile.main.monitor_config[0].protocol == "HTTPS" &&
      azurerm_traffic_manager_profile.main.monitor_config[0].port == 443 &&
      azurerm_traffic_manager_profile.main.monitor_config[0].path == "/health" &&
      azurerm_traffic_manager_azure_endpoint.regional["primary"].priority == 1 &&
      azurerm_traffic_manager_azure_endpoint.regional["secondary"].priority == 2
    )
    error_message = "Expected primary-first DNS routing with an HTTPS health probe."
  }

  assert {
    condition = alltrue([
      for role, app in azurerm_linux_web_app.regional :
      app.https_only && app.site_config[0].health_check_path == "/health" &&
      app.site_config[0].health_check_eviction_time_in_min == 10 &&
      contains(keys(app.app_settings), "APPLICATIONINSIGHTS_CONNECTION_STRING") &&
      azurerm_linux_web_app_slot.staging[role].https_only
    ])
    error_message = "Both regional apps should use HTTPS, readiness checks and telemetry, and have an HTTPS-only staging slot."
  }

  assert {
    condition = alltrue([
      for region in ["primary", "secondary"] :
      azurerm_linux_web_app.regional[region].site_config[0].application_stack[0].dotnet_version == "10.0" &&
      azurerm_linux_web_app_slot.staging[region].site_config[0].application_stack[0].dotnet_version == "10.0"
    ])
    error_message = "Both regional apps and staging slots must default to .NET 10."
  }
}

run "runtime_override_reaches_both_regions_and_slots" {
  command = plan

  variables {
    dotnet_version = "8.0"
  }

  assert {
    condition = alltrue([
      for region in ["primary", "secondary"] :
      azurerm_linux_web_app.regional[region].site_config[0].application_stack[0].dotnet_version == "8.0" &&
      azurerm_linux_web_app_slot.staging[region].site_config[0].application_stack[0].dotnet_version == "8.0"
    ])
    error_message = "A runtime override must reach both regional apps and both staging slots."
  }
}

run "monitoring_off_slots_on" {
  command = plan

  variables {
    enable_monitoring = false
  }

  assert {
    condition = (
      length(azurerm_application_insights.regional) == 0 &&
      length(azurerm_monitor_diagnostic_setting.app_service) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_linux_web_app.regional) == 2 &&
      length(azurerm_linux_web_app_slot.staging) == 2 &&
      length(azurerm_traffic_manager_azure_endpoint.regional) == 2 &&
      alltrue([for a in azurerm_linux_web_app.regional : !contains(keys(a.app_settings), "APPLICATIONINSIGHTS_CONNECTION_STRING")]) &&
      alltrue([for a in azurerm_linux_web_app_slot.staging : !contains(keys(a.app_settings), "APPLICATIONINSIGHTS_CONNECTION_STRING")])
    )
    error_message = "Disabling monitoring should omit telemetry without removing either app, slot or endpoint."
  }
}

run "staging_off" {
  command = plan

  variables {
    enable_staging_slot = false
  }

  assert {
    condition = (
      length(azurerm_linux_web_app_slot.staging) == 0 &&
      length(azurerm_linux_web_app.regional) == 2 &&
      length(azurerm_application_insights.regional) == 2
    )
    error_message = "Turning off staging should preserve both regional apps and their telemetry."
  }
}

# AzureRM requires the App Service health path and eviction interval together.
run "omitted_app_health_check" {
  command = plan
  variables {
    health_check_path = null
  }
}
