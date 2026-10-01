output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "fhir_service_url" {
  value = "https://${azurerm_healthcare_fhir_service.main.name}.fhir.azurehealthcareapis.com"
}

output "dicom_service_id" {
  value = azurerm_healthcare_dicom_service.main.id
}

output "storage_account_name" {
  value = azurerm_storage_account.fhir_export.name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}