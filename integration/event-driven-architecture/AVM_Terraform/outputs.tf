output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

# Event Grid Outputs
output "event_grid_topic_name" {
  description = "Name of the Event Grid topic"
  value       = module.topic_main.topic_name
}

output "event_grid_topic_id" {
  description = "ID of the Event Grid topic"
  value       = module.topic_main.resource_id
}

output "event_grid_endpoint" {
  description = "Endpoint URL for publishing events to Event Grid"
  value       = data.azurerm_eventgrid_topic.main_export.endpoint
}

output "event_grid_key" {
  description = "Primary access key for Event Grid topic"
  value       = data.azurerm_eventgrid_topic.main_export.primary_access_key
  sensitive   = true
}

# Service Bus Outputs
output "service_bus_namespace_name" {
  description = "Name of the Service Bus namespace"
  value       = azurerm_servicebus_namespace.main.name
}

output "service_bus_namespace_id" {
  description = "ID of the Service Bus namespace"
  value       = azurerm_servicebus_namespace.main.id
}

output "service_bus_connection_string" {
  description = "Primary connection string for Service Bus namespace"
  value       = azurerm_servicebus_namespace.main.default_primary_connection_string
  sensitive   = true
}

output "service_bus_events_topic_name" {
  description = "Name of the events Service Bus topic"
  value       = azurerm_servicebus_topic.events.name
}

# Function App Outputs
output "eventgrid_function_app_name" {
  description = "Name of the Event Grid processor Function App"
  value       = azurerm_function_app_flex_consumption.eventgrid_processor.name
}

output "eventgrid_function_app_id" {
  description = "ID of the Event Grid processor Function App"
  value       = azurerm_function_app_flex_consumption.eventgrid_processor.id
}

output "eventgrid_function_app_default_hostname" {
  description = "Default hostname of the Event Grid processor Function App"
  value       = azurerm_function_app_flex_consumption.eventgrid_processor.default_hostname
}

output "servicebus_function_app_name" {
  description = "Name of the Service Bus processor Function App"
  value       = azurerm_function_app_flex_consumption.servicebus_processor.name
}

output "servicebus_function_app_id" {
  description = "ID of the Service Bus processor Function App"
  value       = azurerm_function_app_flex_consumption.servicebus_processor.id
}

output "servicebus_function_app_default_hostname" {
  description = "Default hostname of the Service Bus processor Function App"
  value       = azurerm_function_app_flex_consumption.servicebus_processor.default_hostname
}

# Logic App Outputs
output "logic_app_name" {
  description = "Name of the Logic App workflow"
  value       = var.enable_logic_apps ? azurerm_logic_app_workflow.main[0].name : null
}

output "logic_app_id" {
  description = "ID of the Logic App workflow"
  value       = var.enable_logic_apps ? azurerm_logic_app_workflow.main[0].id : null
}

# Storage Outputs
output "storage_account_name" {
  description = "Name of the storage account"
  value       = azurerm_storage_account.main.name
}

output "storage_account_id" {
  description = "ID of the storage account"
  value       = azurerm_storage_account.main.id
}

output "event_archive_container_name" {
  description = "Name of the event archive container"
  value       = var.enable_event_archive ? azurerm_storage_container.event_archive[0].name : null
}

output "deadletter_container_name" {
  description = "Name of the dead-letter container"
  value       = azurerm_storage_container.deadletter.name
}

# Key Vault Outputs
output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "key_vault_id" {
  description = "ID of the Key Vault"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

# Monitoring Outputs
output "application_insights_name" {
  description = "Name of Application Insights"
  value       = one(azurerm_application_insights.main[*].name)
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = one(azurerm_application_insights.main[*].instrumentation_key)
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].name)
}

# Managed Identity Outputs
output "eventgrid_function_principal_id" {
  description = "Principal ID of the Event Grid Function App managed identity"
  value       = azurerm_function_app_flex_consumption.eventgrid_processor.identity[0].principal_id
}

output "servicebus_function_principal_id" {
  description = "Principal ID of the Service Bus Function App managed identity"
  value       = azurerm_function_app_flex_consumption.servicebus_processor.identity[0].principal_id
}

output "logic_app_principal_id" {
  description = "Principal ID of the Logic App managed identity"
  value       = var.enable_logic_apps ? azurerm_logic_app_workflow.main[0].identity[0].principal_id : null
}

# Deployment Information
output "deployment_instructions" {
  description = "Next steps for deployment"
  value       = <<-EOT
    Event-Driven Architecture deployed successfully!
    
    Next Steps:
    1. Deploy Function App code to:
       - ${azurerm_function_app_flex_consumption.eventgrid_processor.name}
       - ${azurerm_function_app_flex_consumption.servicebus_processor.name}
    
    2. Configure Logic App workflow (if enabled)
    
    3. Test event publishing:
       Event Grid Endpoint: ${data.azurerm_eventgrid_topic.main_export.endpoint}
       
    4. Monitor events in Application Insights:
       ${coalesce(one(azurerm_application_insights.main[*].name), "disabled")}
    
    5. View logs in Log Analytics:
       ${coalesce(one(azurerm_log_analytics_workspace.main[*].name), "disabled")}
    
    For detailed examples, see the examples/ directory.
  EOT
}
