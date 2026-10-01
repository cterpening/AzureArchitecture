output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "acs_connection_string" {
  value     = azurerm_communication_service.acs.primary_connection_string
  sensitive = true
}

output "email_service_id" {
  value = azurerm_email_communication_service.email.id
}

output "managed_domain_sender" {
  value = azurerm_email_communication_service_domain.domain.from_sender_domain
}

output "storage_account_name" {
  value = azurerm_storage_account.storage.name
}