output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "cyclecloud_vm_private_ip" {
  description = "Private IP address of the CycleCloud VM."
  value       = azurerm_linux_virtual_machine.cyclecloud.private_ip_address
}

output "cyclecloud_vm_id" {
  description = "Resource ID of the CycleCloud VM."
  value       = azurerm_linux_virtual_machine.cyclecloud.id
}

output "storage_account_name" {
  description = "Name of the CycleCloud locker storage account."
  value       = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}