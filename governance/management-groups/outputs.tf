output "platform_mg_id" {
  description = "Platform management group ID"
  value       = azurerm_management_group.platform.id
}

output "workloads_mg_id" {
  description = "Workloads management group ID"
  value       = azurerm_management_group.workloads.id
}

output "sandbox_mg_id" {
  description = "Sandbox management group ID"
  value       = azurerm_management_group.sandbox.id
}

output "decommissioned_mg_id" {
  description = "Decommissioned management group ID"
  value       = azurerm_management_group.decommissioned.id
}
