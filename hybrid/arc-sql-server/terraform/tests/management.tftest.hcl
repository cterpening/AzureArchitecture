mock_provider "azurerm" {
  mock_data "azurerm_arc_machine" {
    defaults = {
      id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-pilot/providers/Microsoft.HybridCompute/machines/SQLPILOT"
      os_type  = "windows"
      location = "eastus2"
    }
  }
}
run "default_foundation" {
  command = plan
  assert {
    condition     = length(azurerm_arc_machine_extension.sql) == 0 && length(azurerm_resource_policy_assignment.sql) == 0
    error_message = "Onboarding requires an explicitly selected existing Arc machine."
  }
}
run "observe_existing_extension" {
  command = plan
  variables {
    arc_sql_host = {
      resource_group_name      = "sql-pilot"
      machine_name             = "SQLPILOT"
      query_audit_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/audit/providers/Microsoft.OperationalInsights/workspaces/central"
    }
  }
  assert {
    condition = (
      length(azurerm_arc_machine_extension.sql) == 0 &&
      azurerm_monitor_diagnostic_setting.query_audit[0].log_analytics_workspace_id == var.arc_sql_host.query_audit_workspace_id &&
      azurerm_resource_policy_assignment.sql[0].resource_id == data.azurerm_arc_machine.sql[0].id &&
      jsondecode(azurerm_policy_definition.sql[0].policy_rule).then.effect == "auditIfNotExists"
    )
    error_message = "Observe the existing extension's license and restrict the audit to the selected machine."
  }
}
run "manage_new_extension" {
  command = plan
  variables {
    arc_sql_host = { resource_group_name = "sql-pilot", machine_name = "SQLPILOT", extension = { license_type = "LicenseOnly", excluded_instances = ["SECOND"] } }
  }
  assert {
    condition = (
      azurerm_arc_machine_extension.sql[0].publisher == "Microsoft.AzureData" &&
      azurerm_arc_machine_extension.sql[0].type == "WindowsAgent.SqlServer" &&
      jsondecode(azurerm_arc_machine_extension.sql[0].settings).SqlManagement.IsEnabled &&
      jsondecode(azurerm_arc_machine_extension.sql[0].settings).LicenseType == "LicenseOnly" &&
      jsondecode(azurerm_arc_machine_extension.sql[0].settings).ExcludedSqlInstances[0] == "SECOND"
    )
    error_message = "Honor explicit management, license and excluded SQL instances."
  }
}
run "reject_unrecognized_license" {
  command = plan
  variables {
    arc_sql_host = { resource_group_name = "sql-pilot", machine_name = "SQLPILOT", extension = { license_type = "Unknown" } }
  }
  expect_failures = [var.arc_sql_host]
}
