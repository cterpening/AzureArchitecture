mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
  mock_resource "azurerm_monitor_action_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-svchealth-dev/providers/Microsoft.Insights/actionGroups/ag-svchealth-dev" }
  }
}

run "default_alerts" {
  command = plan

  assert {
    condition = alltrue([
      for alert in [
        azurerm_monitor_activity_log_alert.service_issue,
        azurerm_monitor_activity_log_alert.planned_maintenance,
        azurerm_monitor_activity_log_alert.health_advisory
      ] :
      alert.location == "global" &&
      one(alert.scopes) == "/subscriptions/00000000-0000-0000-0000-000000000001" &&
      one(alert.action).action_group_id == azurerm_monitor_action_group.main.id &&
      one(alert.criteria).category == "ServiceHealth" &&
      length(one(one(alert.criteria).service_health).services) == 0 &&
      toset(one(one(alert.criteria).service_health).locations) == toset(["eastus2", "westus2", "Global"])
    ])
    error_message = "All three global subscription alerts must use the operations action group and the default Service Health filters."
  }
  assert {
    condition = (
      toset(one(one(azurerm_monitor_activity_log_alert.service_issue.criteria).service_health).events) == toset(["Incident"]) &&
      toset(one(one(azurerm_monitor_activity_log_alert.planned_maintenance.criteria).service_health).events) == toset(["Maintenance"]) &&
      toset(one(one(azurerm_monitor_activity_log_alert.health_advisory.criteria).service_health).events) == toset(["Informational", "ActionRequired"])
    )
    error_message = "Keep the incident, maintenance and advisory event types on their respective rules."
  }
  assert {
    condition = (
      azurerm_monitor_action_group.main.short_name == "svchealth" &&
      one(azurerm_monitor_action_group.main.email_receiver).name == "ops-email" &&
      one(azurerm_monitor_action_group.main.email_receiver).email_address == "ops-team@example.com" &&
      one(azurerm_monitor_action_group.main.email_receiver).use_common_alert_schema &&
      azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    )
    error_message = "Send common-schema emails to the default operations address and keep the monitoring workspace."
  }
}

run "custom_filters_and_recipient" {
  command = plan
  variables {
    location            = "northeurope"
    monitored_regions   = ["westeurope"]
    monitored_services  = ["Azure SQL Database", "Storage"]
    alert_email_address = "alerts@example.org"
    enable_monitoring   = false
  }

  assert {
    condition = alltrue([
      for alert in [
        azurerm_monitor_activity_log_alert.service_issue,
        azurerm_monitor_activity_log_alert.planned_maintenance,
        azurerm_monitor_activity_log_alert.health_advisory
      ] :
      alert.location == "global" &&
      toset(one(one(alert.criteria).service_health).locations) == toset(var.monitored_regions) &&
      toset(one(one(alert.criteria).service_health).services) == toset(var.monitored_services) &&
      one(alert.action).action_group_id == azurerm_monitor_action_group.main.id
    ])
    error_message = "Custom service and region filters must reach every global alert regardless of the resource group location."
  }
  assert {
    condition = (
      one(azurerm_monitor_action_group.main.email_receiver).email_address == var.alert_email_address &&
      one(azurerm_monitor_action_group.main.email_receiver).use_common_alert_schema &&
      azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    )
    error_message = "The action group must use the selected recipient and monitoring workspace must remain present."
  }
}
