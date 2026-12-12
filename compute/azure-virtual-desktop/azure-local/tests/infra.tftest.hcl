mock_provider "azurerm" {}
variables {
  resource_group_name        = "avd"
  location                   = "eastus2"
  pilot_group_id             = "00000000-0000-0000-0000-000000000011"
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log"
}
run "local_pool_and_remote_app" {
  command = plan
  assert {
    condition = (
      azurerm_virtual_desktop_host_pool.local.preferred_app_group_type == "RailApplications" &&
      azurerm_virtual_desktop_application_group.local.type == "RemoteApp" &&
      azurerm_virtual_desktop_application.pad.path == "C:\\Program Files\\AvdPilot\\ProfilePad.exe" &&
      azurerm_virtual_desktop_application.pad.command_line_argument_policy == "DoNotAllow" &&
      azurerm_role_assignment.pilot.principal_id == var.pilot_group_id &&
      azurerm_role_assignment.pilot.role_definition_name == "Desktop Virtualization User" &&
      azurerm_monitor_diagnostic_setting.health.log_analytics_workspace_id == var.log_analytics_workspace_id
    )
    error_message = "Publish the enrolled guest executable to the pilot group through the dedicated AVD pool."
  }
}
