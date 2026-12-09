# Resource Group
output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_location" {
  description = "Location of the resource group"
  value       = azurerm_resource_group.main.location
}

# Event Hub
output "event_hub_namespace_name" {
  description = "Name of the Event Hub namespace"
  value       = nonsensitive(module.namespace_main.resource.name)
}

output "event_hub_name" {
  description = "Name of the Event Hub"
  value       = azurerm_eventhub.input.name
}

output "event_hub_connection_string" {
  description = "Connection string for Event Hub producer"
  value       = azurerm_eventhub_authorization_rule.producer.primary_connection_string
  sensitive   = true
}

# Stream Analytics
output "stream_analytics_job_name" {
  description = "Name of the Stream Analytics job"
  value       = azurerm_stream_analytics_job.main.name
}

output "stream_analytics_job_id" {
  description = "ID of the Stream Analytics job"
  value       = azurerm_stream_analytics_job.main.id
}

# SQL Database
output "sql_server_name" {
  description = "Name of the SQL Server"
  value       = var.enable_sql_output ? azurerm_mssql_server.main[0].name : null
}

output "sql_server_fqdn" {
  description = "Fully qualified domain name of the SQL Server"
  value       = var.enable_sql_output ? azurerm_mssql_server.main[0].fully_qualified_domain_name : null
}

output "sql_database_name" {
  description = "Name of the SQL Database"
  value       = var.enable_sql_output ? azurerm_mssql_database.main[0].name : null
}

output "sql_admin_username" {
  description = "SQL Server administrator username"
  value       = var.enable_sql_output ? local.sql_admin_login : null
}

output "sql_connection_string" {
  description = "SQL Database connection string"
  value       = var.enable_sql_output ? "Server=tcp:${azurerm_mssql_server.main[0].fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.main[0].name};User ID=${local.sql_admin_login};Password=<password>;Encrypt=True;" : null
  sensitive   = true
}

# Storage Account
output "storage_account_name" {
  description = "Name of the storage account"
  value       = azurerm_storage_account.main.name
}

output "storage_account_primary_connection_string" {
  description = "Primary connection string for the storage account"
  value       = azurerm_storage_account.main.primary_connection_string
  sensitive   = true
}

output "storage_containers" {
  description = "Names of storage containers"
  value = {
    raw       = azurerm_storage_container.raw.name
    processed = var.enable_storage_output ? azurerm_storage_container.processed[0].name : null
    archived  = azurerm_storage_container.archived.name
  }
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
output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = (var.enable_monitoring && var.enable_diagnostics) ? one(azurerm_log_analytics_workspace.main[*].id) : null
}

output "application_insights_name" {
  description = "Name of Application Insights"
  value       = (var.enable_monitoring && var.enable_diagnostics) ? azurerm_application_insights.main[0].name : null
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = (var.enable_monitoring && var.enable_diagnostics) ? azurerm_application_insights.main[0].instrumentation_key : null
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = (var.enable_monitoring && var.enable_diagnostics) ? azurerm_application_insights.main[0].connection_string : null
  sensitive   = true
}

# Deployment Information
output "deployment_instructions" {
  description = "Instructions for using the deployed resources"
  value       = <<-EOT
    Real-time Analytics with Stream Analytics has been deployed successfully!
    
    Next Steps:
    1. Start the Stream Analytics job:
       az stream-analytics job start --resource-group ${azurerm_resource_group.main.name} --name ${azurerm_stream_analytics_job.main.name}
    
    2. Send test events to Event Hub:
       Use the connection string from 'event_hub_connection_string' output
    
    3. ${var.enable_sql_output ? "Create the SQL table:\n       Run the SQL script in examples/create-table.sql" : "SQL output is disabled"}
    
    4. Monitor the job:
       - Azure Portal: Stream Analytics job metrics
       - Log Analytics: Query diagnostic logs
       - Application Insights: Performance monitoring
    
    5. View results:
       ${var.enable_sql_output ? "- SQL Database: Query the AggregatedEvents table" : ""}
       ${var.enable_storage_output ? "- Storage Account: Check the processed-events container" : ""}
       ${var.enable_power_bi_output ? "- Power BI: View the real-time dashboard" : ""}
    
    Resources:
    - Resource Group: ${azurerm_resource_group.main.name}
    - Event Hub: ${azurerm_eventhub.input.name}
    - Stream Analytics Job: ${azurerm_stream_analytics_job.main.name}
    ${var.enable_sql_output ? "- SQL Server: ${azurerm_mssql_server.main[0].fully_qualified_domain_name}" : ""}
    - Storage Account: ${azurerm_storage_account.main.name}
  EOT
}
