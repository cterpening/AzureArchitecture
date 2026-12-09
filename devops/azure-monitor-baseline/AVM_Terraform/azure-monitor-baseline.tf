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

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "errors" {
  name                 = "alert-errors-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  scopes               = [one(azurerm_log_analytics_workspace.main[*].id)]
  evaluation_frequency = "PT5M"
  window_duration      = "PT15M"
  severity             = 2

  criteria {
    query                   = "requests | where resultCode >= 500 | summarize count() by bin(timestamp, 5m) | where count_ > ${var.error_threshold}"
    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = var.error_threshold
  }

  action {
    action_groups = [one(module.actiongroup_main[*].resource_id)]
  }

  tags = local.common_tags
}
