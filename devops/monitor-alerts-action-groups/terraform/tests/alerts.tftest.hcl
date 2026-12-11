mock_provider "azurerm" {
  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-alerts" }
  }
  mock_resource "azurerm_monitor_action_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-alerts/providers/Microsoft.Insights/actionGroups/ops" }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-alerts/providers/Microsoft.OperationalInsights/workspaces/log-alerts" }
  }
}

run "resource_group_deletion" {
  command = plan

  assert {
    condition = (
      azurerm_monitor_activity_log_alert.resource_delete.name == "alert-resource-delete-dev" &&
      azurerm_monitor_activity_log_alert.resource_delete.location == "global" &&
      azurerm_monitor_activity_log_alert.resource_delete.resource_group_name == azurerm_resource_group.main.name &&
      one(azurerm_monitor_activity_log_alert.resource_delete.scopes) == azurerm_resource_group.main.id &&
      one(azurerm_monitor_activity_log_alert.resource_delete.criteria).category == "Administrative" &&
      one(azurerm_monitor_activity_log_alert.resource_delete.criteria).operation_name == "Microsoft.Resources/resourceGroups/delete" &&
      one(azurerm_monitor_activity_log_alert.resource_delete.action).action_group_id == azurerm_monitor_action_group.main.id
    )
    error_message = "Keep the global activity alert scoped to this resource group's deletion operation and route it to the configured action group."
  }

  assert {
    condition = (
      one(azurerm_monitor_action_group.main.email_receiver).email_address == "ops-team@example.com" &&
      one(azurerm_monitor_action_group.main.email_receiver).use_common_alert_schema &&
      azurerm_log_analytics_workspace.main.sku == "PerGB2018" &&
      azurerm_log_analytics_workspace.main.retention_in_days == 30
    )
    error_message = "Retain the default email receiver, common alert schema and 30-day Log Analytics workspace."
  }
}

run "regional_workload_and_custom_receiver" {
  command = plan

  variables {
    location            = "westus2"
    environment         = "stage"
    alert_email_address = "test-ops@example.org"
    enable_monitoring   = false
    log_retention_days  = 60
  }

  assert {
    condition = (
      azurerm_monitor_activity_log_alert.resource_delete.name == "alert-resource-delete-stage" &&
      azurerm_monitor_activity_log_alert.resource_delete.location == "global" &&
      azurerm_monitor_metric_alert.cpu_high.target_resource_location == "westus2" &&
      azurerm_monitor_scheduled_query_rules_alert_v2.error_logs.location == "westus2" &&
      one(azurerm_monitor_metric_alert.cpu_high.scopes) == azurerm_resource_group.main.id &&
      one(azurerm_monitor_scheduled_query_rules_alert_v2.error_logs.scopes) == azurerm_log_analytics_workspace.main.id &&
      one(azurerm_monitor_metric_alert.cpu_high.action).action_group_id == azurerm_monitor_action_group.main.id &&
      one(one(azurerm_monitor_scheduled_query_rules_alert_v2.error_logs.action).action_groups) == azurerm_monitor_action_group.main.id &&
      one(azurerm_monitor_action_group.main.email_receiver).email_address == var.alert_email_address
    )
    error_message = "Changing the workload region and email must preserve the global deletion alert and the regional alerts' scopes and notification routes."
  }

  assert {
    condition = (
      azurerm_log_analytics_workspace.main.sku == "PerGB2018" &&
      azurerm_log_analytics_workspace.main.retention_in_days == 60 &&
      azurerm_log_analytics_workspace.main.location == "westus2"
    )
    error_message = "The monitoring starter always keeps its workspace and must honor the configured location and retention."
  }
}
