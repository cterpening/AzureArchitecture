resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "appi-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = merge(local.common_tags, var.tags)
}

# Standard web test — pings the health endpoint every 5 min from 3 locations
resource "azurerm_application_insights_standard_web_test" "health" {
  count                   = var.enable_monitoring ? 1 : 0
  name                    = "webtest-health-${local.name_prefix}"
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  application_insights_id = azurerm_application_insights.main[0].id
  geo_locations           = ["us-ca-sjc-azr", "us-va-ash-azr", "emea-nl-ams-azr"]
  frequency               = 300 # seconds
  timeout                 = 30
  enabled                 = true
  tags                    = merge(local.common_tags, var.tags)

  request {
    url = "https://${azurerm_linux_web_app.main.default_hostname}${var.health_path}"
  }

  validation_rules {
    expected_status_code        = 200
    ssl_check_enabled           = true
    ssl_cert_remaining_lifetime = 7
  }
}

# Alert fires when availability drops below threshold
resource "azurerm_monitor_metric_alert" "availability" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-availability-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_application_insights.main[0].id]
  description         = "Fires when health endpoint availability drops below ${var.availability_threshold}%"
  severity            = 1
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = merge(local.common_tags, var.tags)

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "availabilityResults/availabilityPercentage"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = var.availability_threshold
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }
}

resource "azurerm_monitor_action_group" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "ag-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "healthalert"
  tags                = merge(local.common_tags, var.tags)

  email_receiver {
    name          = "ops-email"
    email_address = var.alert_email
  }
}

resource "azurerm_monitor_diagnostic_setting" "app_service" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-app-service"
  target_resource_id         = azurerm_linux_web_app.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
