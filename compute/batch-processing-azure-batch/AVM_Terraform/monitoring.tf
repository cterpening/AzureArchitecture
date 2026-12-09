# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days

  tags = local.common_tags
}

# Application Insights
resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = local.app_insights_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  application_type    = var.application_insights_type
  workspace_id        = azurerm_log_analytics_workspace.main[0].id

  tags = local.common_tags
}

# Action Group for Alerts
resource "azurerm_monitor_action_group" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "ag-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "batch-ag"

  email_receiver {
    name          = "sendtoadmin"
    email_address = "admin@example.com"
  }

  tags = local.common_tags
}

# Alert: High Task Failure Rate
resource "azurerm_monitor_metric_alert" "task_failures" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-batch-task-failures-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [module.batch_main.resource_id]
  description         = "Alert when task failure rate exceeds threshold"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Batch/batchAccounts"
    metric_name      = "TaskFailEvent"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 10
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}

# Alert: Pool Allocation Failures
resource "azurerm_monitor_metric_alert" "pool_allocation_failures" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-batch-pool-failures-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [module.batch_main.resource_id]
  description         = "Alert when pool allocation fails"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Batch/batchAccounts"
    metric_name      = "PoolCreateEvent"
    aggregation      = "Total"
    operator         = "LessThan"
    threshold        = 1
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}

# Alert: High Core Count Usage
resource "azurerm_monitor_metric_alert" "core_count" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-batch-core-count-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [module.batch_main.resource_id]
  description         = "Alert when core count approaches quota"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.Batch/batchAccounts"
    metric_name      = "CoreCount"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80 # Adjust based on your quota
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}

# Alert: Storage Account Availability
resource "azurerm_monitor_metric_alert" "storage_availability" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-storage-availability-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_storage_account.main.id]
  description         = "Alert when storage availability drops"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Storage/storageAccounts"
    metric_name      = "Availability"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 99
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}
