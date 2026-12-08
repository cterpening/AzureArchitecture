output "front_door_endpoint_hostname" {
  value = azurerm_cdn_frontdoor_endpoint.main.host_name
}

output "front_door_profile_id" {
  value = azurerm_cdn_frontdoor_profile.main.id
}

output "waf_policy_id" {
  value = azurerm_cdn_frontdoor_firewall_policy.main.id
}

output "web_app_hostname" {
  value = azurerm_linux_web_app.main.default_hostname
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}