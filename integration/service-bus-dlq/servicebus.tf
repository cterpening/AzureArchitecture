resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_servicebus_namespace" "main" {
  name                = local.namespace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "Standard"
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_queue" "orders" {
  name         = local.queue_name
  namespace_id = azurerm_servicebus_namespace.main.id

  max_delivery_count                   = var.max_delivery_count
  dead_lettering_on_message_expiration = true
  lock_duration                        = "PT1M"
  default_message_ttl                  = "P14D"
}

resource "azurerm_servicebus_queue" "dlq_processor" {
  name         = local.dlq_processor_name
  namespace_id = azurerm_servicebus_namespace.main.id

  max_delivery_count  = 3
  lock_duration       = "PT5M"
  default_message_ttl = "P7D"
}

resource "azurerm_monitor_diagnostic_setting" "sb" {
  name                       = "diag-${local.namespace_name}"
  target_resource_id         = azurerm_servicebus_namespace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "OperationalLogs"
  }
  enabled_log {
    category = "VNetAndIPFilteringLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
