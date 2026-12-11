mock_provider "azurerm" {}

override_resource {
  target          = azurerm_resource_group.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-azure-advisor-dev" }
}

override_resource {
  target          = azurerm_monitor_action_group.advisor
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-azure-advisor-dev/providers/Microsoft.Insights/actionGroups/ag-advisor-dev" }
}

run "recommendations_notify_the_action_group" {
  command = plan

  assert {
    condition = (
      azurerm_monitor_activity_log_alert.advisor.name == "alert-advisor-advisor-dev" &&
      azurerm_monitor_activity_log_alert.advisor.enabled &&
      azurerm_monitor_activity_log_alert.advisor.location == "global" &&
      one(azurerm_monitor_activity_log_alert.advisor.scopes) == azurerm_resource_group.main.id &&
      one(azurerm_monitor_activity_log_alert.advisor.criteria).category == "Recommendation" &&
      alltrue([for field, value in one(azurerm_monitor_activity_log_alert.advisor.criteria) :
        field == "category" || value == null || try(length(value) == 0, false)
      ]) &&
      one(azurerm_monitor_activity_log_alert.advisor.action).action_group_id == azurerm_monitor_action_group.advisor.id &&
      one(azurerm_monitor_action_group.advisor.email_receiver).email_address == "alerts@example.com" &&
      length(azurerm_user_assigned_identity.main) == 1
    )
    error_message = "The global alert must match all Recommendation events in the starter group and notify its email action group."
  }
}

run "regional_workspace_and_custom_recipient" {
  command = plan
  variables {
    location          = "northeurope"
    alert_email       = "advisor-team@example.org"
    enable_monitoring = false
  }

  assert {
    condition = (
      azurerm_resource_group.main.location == "northeurope" &&
      azurerm_log_analytics_workspace.this.location == "northeurope" &&
      azurerm_log_analytics_workspace.this.sku == "PerGB2018" &&
      length(azurerm_user_assigned_identity.main) == 0 &&
      azurerm_monitor_activity_log_alert.advisor.location == "global" &&
      one(azurerm_monitor_activity_log_alert.advisor.action).action_group_id == azurerm_monitor_action_group.advisor.id &&
      one(azurerm_monitor_action_group.advisor.email_receiver).email_address == var.alert_email
    )
    error_message = "The optional identity and workload region must leave the global email alert and regional workspace in place."
  }
}
