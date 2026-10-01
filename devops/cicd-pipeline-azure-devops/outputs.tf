# Resource Group
output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_location" {
  description = "Location of the resource group"
  value       = azurerm_resource_group.main.location
}

# App Service
output "app_service_name" {
  description = "Name of the App Service"
  value       = azurerm_linux_web_app.main.name
}

output "app_service_default_hostname" {
  description = "Default hostname of the App Service"
  value       = azurerm_linux_web_app.main.default_hostname
}

output "app_service_url" {
  description = "URL of the App Service"
  value       = "https://${azurerm_linux_web_app.main.default_hostname}"
}

output "app_service_principal_id" {
  description = "Principal ID of the App Service managed identity"
  value       = azurerm_linux_web_app.main.identity[0].principal_id
}

output "deployment_slot_name" {
  description = "Name of the deployment slot"
  value       = var.enable_deployment_slots ? azurerm_linux_web_app_slot.staging[0].name : null
}

output "deployment_slot_hostname" {
  description = "Hostname of the deployment slot"
  value       = var.enable_deployment_slots ? azurerm_linux_web_app_slot.staging[0].default_hostname : null
}

# SQL Database
output "sql_server_name" {
  description = "Name of the SQL Server"
  value       = azurerm_mssql_server.main.name
}

output "sql_server_fqdn" {
  description = "Fully qualified domain name of the SQL Server"
  value       = azurerm_mssql_server.main.fully_qualified_domain_name
}

output "sql_database_name" {
  description = "Name of the SQL Database"
  value       = azurerm_mssql_database.main.name
}

# Storage Account
output "storage_account_name" {
  description = "Name of the Storage Account"
  value       = azurerm_storage_account.main.name
}

output "storage_account_primary_blob_endpoint" {
  description = "Primary blob endpoint of the Storage Account"
  value       = azurerm_storage_account.main.primary_blob_endpoint
}

# Key Vault
output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = var.enable_key_vault ? azurerm_key_vault.main[0].name : null
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = var.enable_key_vault ? azurerm_key_vault.main[0].vault_uri : null
}

# Monitoring
output "application_insights_name" {
  description = "Name of Application Insights"
  value       = var.enable_monitoring ? azurerm_application_insights.main[0].name : null
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = var.enable_monitoring ? azurerm_application_insights.main[0].instrumentation_key : null
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = var.enable_monitoring ? azurerm_application_insights.main[0].connection_string : null
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics Workspace"
  value       = var.enable_monitoring ? azurerm_log_analytics_workspace.main[0].id : null
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics Workspace"
  value       = var.enable_monitoring ? azurerm_log_analytics_workspace.main[0].name : null
}

# Deployment Information
output "deployment_instructions" {
  description = "Instructions for deploying to the infrastructure"
  value       = <<-EOT
    Deployment Instructions:
    
    1. Configure Azure DevOps Service Connection:
       - Name: ${var.project_name}-${local.environment}
       - Subscription: Your Azure subscription
       - Resource Group: ${azurerm_resource_group.main.name}
    
    2. Set Pipeline Variables:
       - azureSubscription: ${var.project_name}-${local.environment}
       - resourceGroupName: ${azurerm_resource_group.main.name}
       - webAppName: ${azurerm_linux_web_app.main.name}
       - sqlServerName: ${azurerm_mssql_server.main.name}
       - sqlDatabaseName: ${azurerm_mssql_database.main.name}
       ${var.enable_key_vault ? "- keyVaultName: ${azurerm_key_vault.main[0].name}" : ""}
    
    3. App Service URL: https://${azurerm_linux_web_app.main.default_hostname}
    ${var.enable_deployment_slots ? "4. Staging Slot URL: https://${azurerm_linux_web_app_slot.staging[0].default_hostname}" : ""}
    
    ${var.enable_monitoring ? "5. Application Insights: ${azurerm_application_insights.main[0].name}" : ""}
  EOT
}