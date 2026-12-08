output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "iothub_hostname" {
  description = "Hostname of the IoT Hub."
  value       = azurerm_iothub.main.hostname
}

output "digital_twins_endpoint" {
  description = "Host name of the Digital Twins instance."
  value       = azurerm_digital_twins_instance.main.host_name
}

output "storage_account_name" {
  description = "Name of the storage account."
  value       = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}