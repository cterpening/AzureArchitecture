output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "privileged_admins_group_id" {
  value = azuread_group.privileged_admins.object_id
}

output "readonly_users_group_id" {
  value = azuread_group.readonly_users.object_id
}

output "policy_definition_id" {
  value = azurerm_policy_definition.require_environment_tag.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}