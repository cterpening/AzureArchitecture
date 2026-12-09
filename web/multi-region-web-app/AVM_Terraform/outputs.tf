output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "traffic_manager_profile_name" {
  description = "Name of the Traffic Manager profile"
  value       = azurerm_traffic_manager_profile.main.name
}

output "traffic_manager_fqdn" {
  description = "Fully qualified domain name of the Traffic Manager profile"
  value       = azurerm_traffic_manager_profile.main.fqdn
}

output "regional_web_app_names" {
  description = "Regional web app names keyed by region role"
  value = {
    for name, app in azurerm_linux_web_app.regional : name => app.name
  }
}

output "regional_web_app_urls" {
  description = "Regional web app URLs keyed by region role"
  value = {
    for name, app in azurerm_linux_web_app.regional : name => "https://${app.default_hostname}"
  }
}

output "regional_app_service_plan_names" {
  description = "Regional App Service plan names keyed by region role"
  value = {
    for name, plan in azurerm_service_plan.regional : name => plan.name
  }
}

output "regional_sql_server_names" {
  description = "Regional SQL Server names keyed by region role"
  value = {
    for name, server in module.sql_regional : name => server.resource_name
  }
}

output "regional_sql_server_fqdns" {
  description = "Regional SQL Server FQDNs keyed by region role"
  value = {
    for name, server in module.sql_regional : name => nonsensitive(server.resource.fully_qualified_domain_name)
  }
}

output "regional_database_names" {
  description = "Regional SQL database names keyed by region role"
  value = {
    for name, db in azurerm_mssql_database.regional : name => db.name
  }
}

output "regional_key_vault_uris" {
  description = "Regional Key Vault URIs keyed by region role"
  value = {
    for name, kv in azurerm_key_vault.regional : name => kv.vault_uri
  }
}

output "regional_application_insights_names" {
  description = "Regional Application Insights names keyed by region role"
  value = {
    for name, ai in azurerm_application_insights.regional : name => ai.name
  }
}

output "regional_staging_slot_urls" {
  description = "Regional staging slot URLs keyed by region role when enabled"
  value = var.enable_staging_slot ? {
    for name, slot in azurerm_linux_web_app_slot.staging : name => "https://${slot.default_hostname}"
  } : {}
}
