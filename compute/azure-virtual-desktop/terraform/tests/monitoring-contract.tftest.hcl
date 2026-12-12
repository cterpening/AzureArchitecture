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

run "arcgis_image_and_desktop" {
  command = plan
  variables {
    arcgis_pro = {
      gallery_image_version_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/images/providers/Microsoft.Compute/galleries/desktop/images/arcgis/versions/4.2.1"
      desktop_group_object_id  = "00000000-0000-0000-0000-000000000019"
    }
  }
  override_resource {
    target          = azurerm_virtual_desktop_application_group.main
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/avd/providers/Microsoft.DesktopVirtualization/applicationGroups/gis" }
  }
  assert {
    condition = (
      length(azurerm_windows_virtual_machine.session_hosts) > 0 &&
      alltrue([for host in azurerm_windows_virtual_machine.session_hosts :
        host.source_image_id == var.arcgis_pro.gallery_image_version_id && host.size == "Standard_NV12ads_A10_v5" &&
      host.license_type == "Windows_Client" && length(host.source_image_reference) == 0]) &&
      one(azurerm_role_assignment.arcgis_desktop).scope == azurerm_virtual_desktop_application_group.main.id &&
      one(azurerm_role_assignment.arcgis_desktop).principal_id == var.arcgis_pro.desktop_group_object_id &&
      one(azurerm_role_assignment.arcgis_desktop).role_definition_name == "Desktop Virtualization User"
    )
    error_message = "The GIS desktop must run the pinned graphics image and grant the group access at its desktop application group."
  }
}

run "reject_mutable_image" {
  command = plan
  variables {
    arcgis_pro = {
      gallery_image_version_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/images/providers/Microsoft.Compute/galleries/desktop/images/arcgis/versions/latest"
      desktop_group_object_id  = "00000000-0000-0000-0000-000000000019"
    }
  }
  expect_failures = [var.arcgis_pro]
}
