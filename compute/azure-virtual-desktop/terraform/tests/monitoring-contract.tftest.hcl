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
  admin_password = format("Mock!%s", sha256("offline-test"))
  project_name   = "audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      length(azurerm_windows_virtual_machine.session_hosts) == var.session_host_count &&
      alltrue([for host in azurerm_windows_virtual_machine.session_hosts :
        one(host.source_image_reference).publisher == "MicrosoftWindowsDesktop" &&
        one(host.source_image_reference).offer == "windows-11" &&
      one(host.source_image_reference).sku == "win11-25h2-avd"])
    )
    error_message = "Every session host must use the Windows 11 Enterprise multi-session 25H2 image."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables {
    enable_monitoring  = false
    session_host_count = 1
  }

  assert {
    condition = (
      length(azurerm_windows_virtual_machine.session_hosts) == var.session_host_count &&
      alltrue([for host in azurerm_windows_virtual_machine.session_hosts :
        one(host.source_image_reference).publisher == "MicrosoftWindowsDesktop" &&
        one(host.source_image_reference).offer == "windows-11" &&
      one(host.source_image_reference).sku == "win11-25h2-avd"])
    )
    error_message = "Every session host must use the Windows 11 Enterprise multi-session 25H2 image."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
