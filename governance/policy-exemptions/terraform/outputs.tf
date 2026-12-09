output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "policy_assignment_id" {
  value = azurerm_resource_group_policy_assignment.audit_disk_encryption.id
}

output "exemption_id" {
  value = azurerm_resource_group_policy_exemption.dev_exemption.id
}
