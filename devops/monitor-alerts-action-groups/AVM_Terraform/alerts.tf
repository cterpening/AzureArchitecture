###############################################################################
# Log Analytics Workspace
###############################################################################
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = var.log_analytics_sku
  retention_in_days   = local.log_retention_days
  tags                = local.tags
}

###############################################################################
# Action Group — email notifications
###############################################################################
module "actiongroup_main" {
  source  = "Azure/avm-res-insights-actiongroup/azurerm"
  version = "0.3.0"

  name             = local.action_group_name
  tags             = local.tags
  enable_telemetry = var.enable_avm_telemetry
  parent_id        = azurerm_resource_group.main.id
  location         = "global"
  short_name       = "opsalert"
  email_receivers  = { operations = { name = "ops-email", email_address = var.alert_email_address, use_common_alert_schema = true } }
}

###############################################################################
# Metric Alert — CPU > 85% on any VM in the resource group
###############################################################################
resource "azurerm_monitor_metric_alert" "cpu_high" {
  name                     = "alert-cpu-high-${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  scopes                   = [azurerm_resource_group.main.id]
  target_resource_type     = "Microsoft.Compute/virtualMachines"
  target_resource_location = var.location
  description              = "Alert when average CPU > 85% for 5 minutes"
  severity                 = 2
  frequency                = "PT5M"
  window_size              = "PT5M"
  tags                     = local.tags

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = module.actiongroup_main.resource_id
  }
}

###############################################################################
# Activity Log Alert — resource deletion in the resource group
###############################################################################
resource "azurerm_monitor_activity_log_alert" "resource_delete" {
  name                = "alert-resource-delete-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_resource_group.main.id]
  description         = "Alert when the resource group is deleted"
  tags                = local.tags

  criteria {
    category       = "Administrative"
    operation_name = "Microsoft.Resources/resourceGroups/delete"
  }

  action {
    action_group_id = module.actiongroup_main.resource_id
  }
}

###############################################################################
# Log Query Alert — detect error-level log entries in workspace
###############################################################################
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "error_logs" {
  name                 = "alert-error-logs-${var.environment}"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  description          = "Alert when > 10 error-level log entries in 5 minutes"
  severity             = 2
  enabled              = true
  scopes               = [azurerm_log_analytics_workspace.main.id]
  evaluation_frequency = "PT5M"
  window_duration      = "PT5M"
  tags                 = local.tags

  criteria {
    query                   = <<-QUERY
      AzureDiagnostics
      | where Level == "Error"
      | summarize ErrorCount = count()
      | where ErrorCount > 10
    QUERY
    time_aggregation_method = "Count"
    threshold               = 0
    operator                = "GreaterThan"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [module.actiongroup_main.resource_id]
  }
}
