# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-azure-red-hat-openshift"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-azure-red-hat-openshift"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

locals {
  export_resource_diagnostics = var.enable_monitoring && var.resource_diagnostic_categories != null
}

data "azurerm_monitor_diagnostic_categories" "workload" {
  count       = local.export_resource_diagnostics ? 1 : 0
  resource_id = azurerm_redhat_openshift_cluster.main.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = local.export_resource_diagnostics ? 1 : 0
  name                       = "diag-azure-red-hat-openshift"
  target_resource_id         = azurerm_redhat_openshift_cluster.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  dynamic "enabled_log" {
    for_each = var.resource_diagnostic_categories.log_categories
    content { category = enabled_log.value }
  }

  dynamic "enabled_log" {
    for_each = var.resource_diagnostic_categories.log_groups
    content { category_group = enabled_log.value }
  }

  dynamic "metric" {
    for_each = var.resource_diagnostic_categories.metrics
    content {
      category = metric.value
      enabled  = true
    }
  }

  lifecycle {
    precondition {
      condition = (
        length(setsubtract(var.resource_diagnostic_categories.log_categories, data.azurerm_monitor_diagnostic_categories.workload[0].log_category_types)) == 0 &&
        length(setsubtract(var.resource_diagnostic_categories.log_groups, data.azurerm_monitor_diagnostic_categories.workload[0].log_category_groups)) == 0 &&
        length(setsubtract(var.resource_diagnostic_categories.metrics, data.azurerm_monitor_diagnostic_categories.workload[0].metrics)) == 0
      )
      error_message = "The resource did not advertise all requested categories. Inspect its diagnostic settings categories before enabling export."
    }
  }
}
