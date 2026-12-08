# ---------------------------------------------------------------------------
# Azure API Management Instance
# ---------------------------------------------------------------------------

resource "azurerm_api_management" "main" {
  name                 = local.apim_name
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  publisher_name       = var.publisher_name
  publisher_email      = var.publisher_email
  sku_name             = "${var.apim_sku}_${var.apim_sku_capacity}"
  virtual_network_type = var.virtual_network_type
  tags                 = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }
}

# ---------------------------------------------------------------------------
# APIM Diagnostic Settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "apim" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-apim-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_api_management.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "GatewayLogs"
  }

  enabled_log {
    category = "DeveloperPortalAuditLogs"
  }

  enabled_log {
    category = "WebSocketConnectionLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# APIM Logger (Application Insights integration)
# ---------------------------------------------------------------------------

resource "azurerm_api_management_logger" "main" {
  name                = "appinsights-logger"
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name

  application_insights {
    instrumentation_key = azurerm_application_insights.main.instrumentation_key
  }
}

# ---------------------------------------------------------------------------
# Sample API — demonstrate APIM configuration
# ---------------------------------------------------------------------------

resource "azurerm_api_management_api" "sample" {
  name                  = "echo-api"
  resource_group_name   = azurerm_resource_group.main.name
  api_management_name   = azurerm_api_management.main.name
  revision              = "1"
  display_name          = "Echo API"
  path                  = "echo"
  protocols             = ["https"]
  subscription_required = false
}

resource "azurerm_api_management_api_operation" "echo_post" {
  operation_id        = "echo-post"
  api_name            = azurerm_api_management_api.sample.name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  display_name        = "Echo POST"
  method              = "POST"
  url_template        = "/echo"
  description         = "Echo back the request body"

  response {
    status_code = 200
    description = "Success"
  }
}

resource "azurerm_api_management_product" "starter" {
  product_id            = "starter"
  api_management_name   = azurerm_api_management.main.name
  resource_group_name   = azurerm_resource_group.main.name
  display_name          = "Starter"
  description           = "Starter product — limited rate"
  subscription_required = true
  approval_required     = false
  published             = true
}

resource "azurerm_api_management_product_api" "starter_echo" {
  api_name            = azurerm_api_management_api.sample.name
  product_id          = azurerm_api_management_product.starter.product_id
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
}
