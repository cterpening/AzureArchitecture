output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "action_group_id" {
  description = "Service Health Action Group resource ID."
  value       = azurerm_monitor_action_group.main.id
}

output "service_issue_alert_id" {
  description = "Service outage alert resource ID."
  value       = azurerm_monitor_activity_log_alert.service_issue.id
}

output "planned_maintenance_alert_id" {
  description = "Planned maintenance alert resource ID."
  value       = azurerm_monitor_activity_log_alert.planned_maintenance.id
}

output "health_advisory_alert_id" {
  description = "Health advisory alert resource ID."
  value       = azurerm_monitor_activity_log_alert.health_advisory.id
}

output "subscription_id" {
  description = "Subscription ID being monitored."
  value       = data.azurerm_client_config.current.subscription_id
}
