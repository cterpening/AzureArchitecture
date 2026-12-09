# Resource Group
output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

# Monitoring
output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.name
}

output "application_insights_name" {
  description = "Name of the Application Insights instance"
  value       = azurerm_application_insights.main.name
}

output "application_insights_instrumentation_key" {
  description = "Application Insights instrumentation key"
  value       = azurerm_application_insights.main.instrumentation_key
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Application Insights connection string"
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

# ---------------------------------------------------------------------------
# TODO: Add architecture-specific outputs below.
# Always mark sensitive values (keys, connection strings, passwords) with
# sensitive = true.
# ---------------------------------------------------------------------------

output "deployment_instructions" {
  description = "Next steps after deployment"
  value       = <<-EOT
    Deployment complete.

    Resource Group : ${azurerm_resource_group.main.name}
    Log Analytics  : ${azurerm_log_analytics_workspace.main.name}
    App Insights   : ${azurerm_application_insights.main.name}

    TODO: Add architecture-specific next steps here.
  EOT
}
