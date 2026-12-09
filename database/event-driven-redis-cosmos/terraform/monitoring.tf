locals {
  monitored_resources = {
    api    = { id = azurerm_linux_web_app.api.id, logs = ["AppServiceConsoleLogs"] }
    worker = { id = azurerm_linux_function_app.worker.id, logs = ["FunctionAppLogs"] }
    source = { id = azurerm_cosmosdb_account.source.id, logs = ["DataPlaneRequests"] }
    cache  = { id = azurerm_managed_redis.cache.id, logs = [] }
  }
}
resource "azurerm_monitor_diagnostic_setting" "workload" {
  for_each                       = var.enable_monitoring ? local.monitored_resources : {}
  name                           = "workspace"
  target_resource_id             = each.value.id
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.main[0].id
  log_analytics_destination_type = each.key == "source" ? "Dedicated" : null
  dynamic "enabled_metric" {
    for_each = each.key == "source" ? [] : ["AllMetrics"]
    content { category = enabled_metric.value }
  }
  dynamic "enabled_log" {
    for_each = each.value.logs
    content { category = enabled_log.value }
  }
}
