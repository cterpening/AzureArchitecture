mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test", location = "eastus2" }
  }

  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}

variables {
  project_name    = "avmtest"
  admin_password  = "Local-Fixture-4!Only"
  resource_suffix = "avm01"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.hostpool_main.resource.load_balancer_type == var.load_balancer_type && module.hostpool_main.resource.maximum_sessions_allowed == var.max_sessions_allowed
    error_message = "The hostpool_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.hostpool_main.resource.load_balancer_type == var.load_balancer_type && module.hostpool_main.resource.maximum_sessions_allowed == var.max_sessions_allowed
    error_message = "The hostpool_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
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
