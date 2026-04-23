output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_location" {
  description = "Location of the resource group"
  value       = azurerm_resource_group.main.location
}

# Event Hubs Outputs
output "eventhub_namespace_name" {
  description = "Name of the Event Hubs namespace"
  value       = azurerm_eventhub_namespace.main.name
}

output "eventhub_namespace_id" {
  description = "ID of the Event Hubs namespace"
  value       = azurerm_eventhub_namespace.main.id
}

output "eventhub_name" {
  description = "Name of the Event Hub"
  value       = azurerm_eventhub.main.name
}

output "eventhub_connection_string" {
  description = "Connection string for the Event Hub (sensitive)"
  value       = azurerm_eventhub_authorization_rule.function_listen.primary_connection_string
  sensitive   = true
}

output "eventhub_partition_count" {
  description = "Number of partitions in the Event Hub"
  value       = azurerm_eventhub.main.partition_count
}

# Function App Outputs
output "function_app_name" {
  description = "Name of the Function App"
  value       = azurerm_linux_function_app.main.name
}

output "function_app_id" {
  description = "ID of the Function App"
  value       = azurerm_linux_function_app.main.id
}

output "function_app_default_hostname" {
  description = "Default hostname of the Function App"
  value       = azurerm_linux_function_app.main.default_hostname
}

output "function_app_principal_id" {
  description = "Principal ID of the Function App managed identity"
  value       = var.enable_managed_identity ? azurerm_linux_function_app.main.identity[0].principal_id : null
}

output "function_app_outbound_ip_addresses" {
  description = "Outbound IP addresses of the Function App"
  value       = azurerm_linux_function_app.main.outbound_ip_addresses
}

# Storage Account Outputs
output "storage_account_name" {
  description = "Name of the storage account"
  value       = azurerm_storage_account.function.name
}

output "storage_account_id" {
  description = "ID of the storage account"
  value       = azurerm_storage_account.function.id
}

output "storage_account_primary_connection_string" {
  description = "Primary connection string for the storage account (sensitive)"
  value       = azurerm_storage_account.function.primary_connection_string
  sensitive   = true
}

# Application Insights Outputs
output "application_insights_name" {
  description = "Name of Application Insights"
  value       = var.enable_application_insights ? azurerm_application_insights.main[0].name : null
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights (sensitive)"
  value       = var.enable_application_insights ? azurerm_application_insights.main[0].instrumentation_key : null
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights (sensitive)"
  value       = var.enable_application_insights ? azurerm_application_insights.main[0].connection_string : null
  sensitive   = true
}

output "application_insights_app_id" {
  description = "App ID of Application Insights"
  value       = var.enable_application_insights ? azurerm_application_insights.main[0].app_id : null
}

# Log Analytics Outputs
output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = var.enable_application_insights ? azurerm_log_analytics_workspace.main[0].name : null
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = var.enable_application_insights ? azurerm_log_analytics_workspace.main[0].id : null
}

# Service Plan Outputs
output "service_plan_name" {
  description = "Name of the App Service Plan"
  value       = var.function_app_plan_type != "Consumption" ? azurerm_service_plan.main[0].name : null
}

output "service_plan_id" {
  description = "ID of the App Service Plan"
  value       = var.function_app_plan_type != "Consumption" ? azurerm_service_plan.main[0].id : null
}

# Deployment Information
output "deployment_instructions" {
  description = "Instructions for deploying function code"
  value       = <<-EOT
    To deploy your function code:
    
    1. Using Azure CLI:
       az functionapp deployment source config-zip \
         --resource-group ${azurerm_resource_group.main.name} \
         --name ${azurerm_linux_function_app.main.name} \
         --src <path-to-your-zip-file>
    
    2. Using VS Code:
       - Install Azure Functions extension
       - Right-click on the function app
       - Select "Deploy to Function App"
    
    3. Using GitHub Actions:
       - Set up deployment credentials
       - Use the publish profile from the portal
    
    Event Hub Connection String is available in the outputs (use terraform output -json to view sensitive values)
  EOT
}

output "monitoring_urls" {
  description = "URLs for monitoring and management"
  value = {
    function_app_url = "https://${azurerm_linux_function_app.main.default_hostname}"
    azure_portal_url = "https://portal.azure.com/#@/resource${azurerm_linux_function_app.main.id}"
    app_insights_url = var.enable_application_insights ? "https://portal.azure.com/#@/resource${azurerm_application_insights.main[0].id}" : null
  }
}