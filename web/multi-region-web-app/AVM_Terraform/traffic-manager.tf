# Traffic Manager Profile
resource "azurerm_traffic_manager_profile" "main" {
  name                   = var.traffic_manager_profile_name
  resource_group_name    = azurerm_resource_group.main.name
  traffic_routing_method = "Priority"

  dns_config {
    relative_name = var.traffic_manager_dns_name
    ttl           = var.traffic_manager_ttl
  }

  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = var.health_check_path
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    tolerated_number_of_failures = 3
  }

  tags = var.tags
}

# Traffic Manager Endpoints
resource "azurerm_traffic_manager_azure_endpoint" "regional" {
  for_each             = local.regions
  name                 = "${each.key}-web-endpoint"
  profile_id           = azurerm_traffic_manager_profile.main.id
  target_resource_id   = azurerm_linux_web_app.regional[each.key].id
  priority             = each.value.priority
  weight               = 100
  enabled              = true
  always_serve_enabled = false
}
