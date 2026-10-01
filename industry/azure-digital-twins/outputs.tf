output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "digital_twins_id" {
  value = azurerm_digital_twins_instance.main.id
}

output "digital_twins_host" {
  value = azurerm_digital_twins_instance.main.host_name
}

output "iothub_id" {
  value = azurerm_iothub.main.id
}

output "eventhub_namespace_id" {
  value = azurerm_eventhub_namespace.main.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}