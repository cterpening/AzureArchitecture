resource "azurerm_role_assignment" "audit_storage" {
  count                = local.audit_to_storage ? 1 : 0
  scope                = var.audit_storage.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_mssql_server.main.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_mssql_server_extended_auditing_policy" "main" {
  count                           = local.audit_to_storage || local.audit_to_monitor ? 1 : 0
  server_id                       = azurerm_mssql_server.main.id
  enabled                         = true
  log_monitoring_enabled          = local.audit_to_monitor
  blob_storage_endpoint           = local.audit_to_storage ? var.audit_storage.blob_endpoint : null
  storage_account_subscription_id = local.audit_to_storage ? split("/", var.audit_storage.id)[2] : null
  retention_in_days               = local.audit_to_storage ? var.backup_retention_days : null
  audit_actions_and_groups = [
    "SUCCESSFUL_DATABASE_AUTHENTICATION_GROUP",
    "FAILED_DATABASE_AUTHENTICATION_GROUP",
    "BATCH_COMPLETED_GROUP",
    "STATEMENT_COMPLETED_GROUP"
  ]
  depends_on = [azurerm_role_assignment.audit_storage]
}

resource "azurerm_mssql_server_security_alert_policy" "main" {
  count                        = var.enable_threat_detection ? 1 : 0
  resource_group_name          = var.resource_group_name
  server_name                  = azurerm_mssql_server.main.name
  state                        = "Enabled"
  email_account_admins_enabled = true
  email_addresses              = var.threat_detection_email == null ? [] : [var.threat_detection_email]
  retention_days               = 30
}

resource "azurerm_monitor_diagnostic_setting" "master_audit" {
  count                      = local.audit_to_monitor ? 1 : 0
  name                       = "${var.sql_server_name}-diagnostics"
  target_resource_id         = "${azurerm_mssql_server.main.id}/databases/master"
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_log { category = "SQLSecurityAuditEvents" }
}

resource "azurerm_monitor_diagnostic_setting" "database" {
  count                      = var.enable_diagnostics && var.log_analytics_workspace_id != null ? 1 : 0
  name                       = "${var.database_name}-diagnostics"
  target_resource_id         = azurerm_mssql_database.main.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  dynamic "enabled_log" {
    for_each = toset(["SQLInsights", "AutomaticTuning", "QueryStoreRuntimeStatistics", "QueryStoreWaitStatistics",
    "Errors", "DatabaseWaitStatistics", "Timeouts", "Blocks", "Deadlocks"])
    content { category = enabled_log.value }
  }
  enabled_metric { category = "Basic" }
}
