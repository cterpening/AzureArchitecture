# API Management
resource "azurerm_api_management" "main" {
  name                = "${var.resource_prefix}-apim-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  publisher_name      = var.apim_publisher_name
  publisher_email     = var.apim_publisher_email
  sku_name            = var.apim_sku
  tags                = var.tags

  identity {
    type = "SystemAssigned"
  }
}

# API Management Logger
moved {
  from = azurerm_api_management_logger.main
  to   = azurerm_api_management_logger.main[0]
}

resource "azurerm_api_management_logger" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "appinsights-logger"
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  resource_id         = azurerm_application_insights.main[0].id

  application_insights {
    instrumentation_key = azurerm_application_insights.main[0].instrumentation_key
  }
}

# API Management API
resource "azurerm_api_management_api" "main" {
  name                  = "functions-api"
  resource_group_name   = azurerm_resource_group.main.name
  api_management_name   = azurerm_api_management.main.name
  revision              = "1"
  display_name          = "Functions API"
  path                  = "api"
  protocols             = ["https"]
  service_url           = "https://${azurerm_linux_function_app.main.default_hostname}/api"
  subscription_required = var.apim_subscription_required
}

# API Management Backend
resource "azurerm_api_management_backend" "main" {
  name                = "functions-backend"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = azurerm_api_management.main.name
  protocol            = "http"
  url                 = "https://${azurerm_linux_function_app.main.default_hostname}/api"

  credentials {
    header = {
      "x-functions-key" = "{{function-key}}"
    }
  }
}

# API Management Policy
resource "azurerm_api_management_api_policy" "main" {
  api_name            = azurerm_api_management_api.main.name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name

  xml_content = <<XML
<policies>
  <inbound>
    <base />
    <set-backend-service backend-id="${azurerm_api_management_backend.main.name}" />
    <rate-limit calls="${var.apim_rate_limit_calls}" renewal-period="${var.apim_rate_limit_period}" />
    <cors allow-credentials="false">
      ${join("\n      ", [for origin in var.cors_allowed_origins : "<origin>${origin}</origin>"])}
      <allowed-methods>
        <method>GET</method>
        <method>POST</method>
        <method>PUT</method>
        <method>DELETE</method>
        <method>OPTIONS</method>
      </allowed-methods>
      <allowed-headers>
        <header>*</header>
      </allowed-headers>
    </cors>
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
XML
}