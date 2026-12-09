output "resource_group_name" { value = azurerm_resource_group.main.name }
output "account_name" { value = module.cognitive_main.name }
output "endpoint" { value = module.cognitive_main.endpoint }
output "system_identity_principal_id" { value = module.cognitive_main.system_assigned_mi_principal_id }
output "primary_access_key" {
  value     = module.cognitive_main.primary_access_key
  sensitive = true
}
