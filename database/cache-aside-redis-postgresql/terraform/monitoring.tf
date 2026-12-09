locals {
  monitored_resources = {
    api    = { id = azurerm_linux_web_app.api.id, logs = ["AppServiceConsoleLogs"] }
    source = { id = azurerm_postgresql_flexible_server.source.id, logs = ["PostgreSQLLogs"] }
    cache  = { id = azurerm_managed_redis.cache.id, logs = [] }
  }
}
resource "azurerm_monitor_diagnostic_setting" "workload" {
  for_each                   = var.enable_monitoring ? local.monitored_resources : {}
  name                       = "workspace"
  target_resource_id         = each.value.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
  enabled_metric { category = "AllMetrics" }
  dynamic "enabled_log" {
    for_each = each.value.logs
    content { category = enabled_log.value }
  }
}
