
module "namespace_main" {
  source  = "Azure/avm-res-servicebus-namespace/azurerm"
  version = "0.5.0"

  name                = local.namespace_name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  managed_identities  = { system_assigned = true }
  network_rule_config = { default_action = "Allow", trusted_services_allowed = false }
  sku                 = "Standard"
  enable_telemetry    = false
}

resource "azurerm_servicebus_queue" "orders" {
  name         = local.queue_name
  namespace_id = module.namespace_main.resource_id

  max_delivery_count                   = var.max_delivery_count
  dead_lettering_on_message_expiration = true
  lock_duration                        = "PT1M"
  default_message_ttl                  = "P14D"
}

resource "azurerm_servicebus_queue" "dlq_processor" {
  name         = local.dlq_processor_name
  namespace_id = module.namespace_main.resource_id

  max_delivery_count  = 3
  lock_duration       = "PT5M"
  default_message_ttl = "P7D"
}

resource "azurerm_monitor_diagnostic_setting" "sb" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-${local.namespace_name}"
  target_resource_id         = module.namespace_main.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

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
