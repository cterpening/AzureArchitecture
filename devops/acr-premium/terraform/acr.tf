
resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Premium"
  admin_enabled       = false
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }

  dynamic "georeplications" {
    for_each = var.geo_replication_locations
    content {
      global_endpoint_routing_enabled = false
      location                        = georeplications.value
      zone_redundancy_enabled         = false
      tags                            = local.tags
    }
  }
}

resource "azurerm_monitor_diagnostic_setting" "acr" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-${local.acr_name}"
  target_resource_id         = azurerm_container_registry.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }
  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
