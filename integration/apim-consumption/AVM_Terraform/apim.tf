###############################################################################
# API Management — Consumption SKU
###############################################################################
module "apim_main" {
  source  = "Azure/avm-res-apimanagement-service/azurerm"
  version = "0.10.0"

  name                = local.apim_name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  managed_identities  = { system_assigned = true }
  publisher_email     = var.publisher_email
  publisher_name      = var.publisher_name
  sku_name            = "Consumption_0"
  enable_telemetry    = false
}

###############################################################################
# Sample API — Echo API (built-in APIM demo)
###############################################################################
resource "azurerm_api_management_api" "echo" {
  name                = "echo-api"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = module.apim_main.name
  revision            = "1"
  display_name        = "Echo API"
  path                = "echo"
  protocols           = ["https"]
  service_url         = "https://httpbin.org"

  import {
    content_format = "openapi"
    content_value  = <<-OPENAPI
      openapi: 3.0.1
      info:
        title: Echo API
        version: "1.0"
      paths:
        /get:
          get:
            summary: Echo GET request
            operationId: echo-get
            responses:
              "200":
                description: Success
    OPENAPI
  }
}

###############################################################################
# API Policy — rate limiting at API level
###############################################################################
resource "azurerm_api_management_api_policy" "echo" {
  api_name            = azurerm_api_management_api.echo.name
  api_management_name = module.apim_main.name
  resource_group_name = azurerm_resource_group.main.name

  xml_content = <<-XML
    <policies>
      <inbound>
        <base />
        <rate-limit-by-key calls="100" renewal-period="60" counter-key="@(context.Subscription?.Key ?? context.Request.IpAddress)" />
        <set-header name="X-Forwarded-For" exists-action="override">
          <value>@(context.Request.IpAddress)</value>
        </set-header>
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

###############################################################################
# Diagnostic Settings (optional)
###############################################################################
resource "azurerm_monitor_diagnostic_setting" "apim" {
  count                      = var.log_analytics_workspace_id != "" ? 1 : 0
  name                       = "diag-${local.apim_name}"
  target_resource_id         = module.apim_main.resource_id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "GatewayLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
