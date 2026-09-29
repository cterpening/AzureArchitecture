output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "action_group_id" {
  description = "Monitor action group ID"
  value       = azurerm_monitor_action_group.advisor.id
}

output "advisor_alert_id" {
  description = "Advisor activity log alert ID"
  value       = azurerm_monitor_activity_log_alert.advisor.id
}

output "log_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = azurerm_log_analytics_workspace.this.id
}
