output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID."
  value       = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_name" {
  description = "Log Analytics workspace name."
  value       = azurerm_log_analytics_workspace.main.name
}

output "action_group_id" {
  description = "Monitor Action Group resource ID."
  value       = azurerm_monitor_action_group.main.id
}

output "cpu_alert_id" {
  description = "CPU metric alert resource ID."
  value       = azurerm_monitor_metric_alert.cpu_high.id
}

output "error_log_alert_id" {
  description = "Log query alert resource ID."
  value       = azurerm_monitor_scheduled_query_rules_alert_v2.error_logs.id
}
