# ---------------------------------------------------------------------------
# Azure Container Registry
# ---------------------------------------------------------------------------

resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.acr_sku
  admin_enabled       = false
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "acr" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-acr-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_container_registry.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }

  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Azure Service Bus (optional async messaging)
# ---------------------------------------------------------------------------

resource "azurerm_servicebus_namespace" "main" {
  count               = var.enable_service_bus ? 1 : 0
  name                = local.sb_namespace_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.service_bus_sku
  tags                = local.common_tags
}

resource "azurerm_servicebus_queue" "orders" {
  count        = var.enable_service_bus ? 1 : 0
  name         = "orders"
  namespace_id = azurerm_servicebus_namespace.main[0].id
}

resource "azurerm_servicebus_queue" "notifications" {
  count        = var.enable_service_bus ? 1 : 0
  name         = "notifications"
  namespace_id = azurerm_servicebus_namespace.main[0].id
}

resource "azurerm_monitor_diagnostic_setting" "servicebus" {
  count                      = var.enable_monitoring && (var.enable_service_bus) ? 1 : 0
  name                       = "diag-sb-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_servicebus_namespace.main[0].id
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.main[*].id)

  enabled_log {
    category = "OperationalLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
