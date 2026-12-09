output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "policy_set_id" {
  value = azurerm_policy_set_definition.caf_baseline.id
}

output "require_tags_policy_id" {
  value = azurerm_policy_definition.require_tags.id
}

output "allowed_locations_policy_id" {
  value = azurerm_policy_definition.allowed_locations.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
