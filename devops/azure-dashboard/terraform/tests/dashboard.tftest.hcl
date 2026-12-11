mock_provider "azurerm" {
  mock_resource "azurerm_portal_dashboard" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-azure-dashboard-dev/providers/Microsoft.Portal/dashboards/dash-ops-dev" }
  }
}

run "operations_dashboard" {
  command = plan

  assert {
    condition = (
      output.dashboard_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-azure-dashboard-dev/providers/Microsoft.Portal/dashboards/dash-ops-dev" &&
      azurerm_portal_dashboard.main.name == "dash-ops-dev" &&
      azurerm_portal_dashboard.main.resource_group_name == "rg-azure-dashboard-dev" &&
      azurerm_portal_dashboard.main.location == "eastus2" &&
      jsondecode(azurerm_portal_dashboard.main.dashboard_properties) == {
        lenses = { "0" = { order = 0, parts = {} } }
        metadata = { model = { timeRange = {
          type  = "MsPortalFx.Composition.Configuration.ValueTypes.TimeRange"
          value = { relative = { duration = 24, timeUnit = 1 } }
        } } }
      } &&
      one(azurerm_log_analytics_workspace.main).retention_in_days == 30 &&
      one(azurerm_user_assigned_identity.main).name == "id-azure-dashboard"
    )
    error_message = "The default dashboard must retain its ARM ID output, original 24-hour lens, workspace and identity."
  }
}

run "dashboard_without_monitoring" {
  command = plan

  variables {
    environment       = "prod"
    location          = "westeurope"
    owner             = "ops@example.org"
    enable_monitoring = false
  }

  assert {
    condition = (
      azurerm_portal_dashboard.main.name == "dash-ops-prod" &&
      azurerm_portal_dashboard.main.resource_group_name == "rg-azure-dashboard-prod" &&
      azurerm_portal_dashboard.main.location == "westeurope" &&
      azurerm_portal_dashboard.main.tags["Owner"] == var.owner &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_user_assigned_identity.main) == 0
    )
    error_message = "The regional dashboard must retain its tags and name when the optional monitoring resources are disabled."
  }
}
