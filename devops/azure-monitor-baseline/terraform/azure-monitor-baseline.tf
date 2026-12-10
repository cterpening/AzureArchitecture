# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

moved {
  from = azurerm_monitor_scheduled_query_rules_alert_v2.errors
  to   = azurerm_monitor_scheduled_query_rules_alert_v2.errors[0]
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "errors" {
  count                = var.enable_monitoring ? 1 : 0
  name                 = "alert-errors-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  scopes               = [one(azurerm_log_analytics_workspace.main[*].id)]
  evaluation_frequency = "PT5M"
  window_duration      = "PT15M"
  severity             = 2

  criteria {
    query                   = "AppRequests | where toint(ResultCode) >= 500"
    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = var.error_threshold
  }

  action {
    action_groups = [one(azurerm_monitor_action_group.main[*].id)]
  }

  tags = local.common_tags
}
