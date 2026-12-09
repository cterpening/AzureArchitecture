# API Management
module "apim_main" {
  source  = "Azure/avm-res-apimanagement-service/azurerm"
  version = "0.10.0"

  name                = "${var.resource_prefix}-apim-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  tags                = var.tags
  resource_group_name = azurerm_resource_group.main.name
  managed_identities  = { system_assigned = true }
  publisher_email     = var.apim_publisher_email
  publisher_name      = var.apim_publisher_name
  sku_name            = var.apim_sku
  enable_telemetry    = false
}

# API Management Logger
moved {
  from = azurerm_api_management_logger.main
  to   = azurerm_api_management_logger.main[0]
}

resource "azurerm_api_management_logger" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "appinsights-logger"
  api_management_name = module.apim_main.name
  resource_group_name = azurerm_resource_group.main.name
  resource_id         = azurerm_application_insights.main[0].id

  application_insights {
    instrumentation_key = azurerm_application_insights.main[0].instrumentation_key
  }
}

# Preserve the existing gateway addresses when adopting optional backend setup.
moved {
  from = azurerm_api_management_api.main
  to   = azurerm_api_management_api.main[0]
}

moved {
  from = azurerm_api_management_backend.main
  to   = azurerm_api_management_backend.main[0]
}

moved {
  from = azurerm_api_management_api_policy.main
  to   = azurerm_api_management_api_policy.main[0]
}

# API Management API
resource "azurerm_api_management_api" "main" {
  count = var.configure_api_backend ? 1 : 0

  name                  = "functions-api"
  resource_group_name   = azurerm_resource_group.main.name
  api_management_name   = module.apim_main.name
  revision              = "1"
  display_name          = "Functions API"
  path                  = "api"
  protocols             = ["https"]
  service_url           = "https://${azurerm_function_app_flex_consumption.main.default_hostname}/api"
  subscription_required = var.apim_subscription_required
}

# APIM needs concrete operations to match incoming requests.
resource "azurerm_api_management_api_operation" "http" {
  for_each = var.configure_api_backend ? {
    list-items  = { method = "GET", path = "/items" }
    get-item    = { method = "GET", path = "/items/{id}" }
    create-item = { method = "POST", path = "/items" }
    update-item = { method = "PUT", path = "/items/{id}" }
    delete-item = { method = "DELETE", path = "/items/{id}" }
    health      = { method = "GET", path = "/health" }
  } : {}

  operation_id        = each.key
  display_name        = each.key
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = module.apim_main.name
  api_name            = azurerm_api_management_api.main[0].name
  method              = each.value.method
  url_template        = each.value.path

  dynamic "template_parameter" {
    for_each = endswith(each.value.path, "/{id}") ? [1] : []
    content {
      name     = "id"
      required = true
      type     = "string"
    }
  }
}

locals {
  function_key_named_value = "function-key"
}

# Resolve the default function key inside ARM so no host keys enter Terraform state.
resource "azurerm_resource_group_template_deployment" "gateway_key" {
  count = var.configure_api_backend ? 1 : 0

  name                = "functions-api-gateway-key"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  parameters_content = jsonencode({
    apiManagementName = { value = module.apim_main.name }
    functionAppId     = { value = azurerm_function_app_flex_consumption.main.id }
  })
  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    metadata       = { keyRevision = var.function_key_revision }
    parameters = {
      apiManagementName = { type = "string" }
      functionAppId     = { type = "string" }
    }
    resources = [{
      type       = "Microsoft.ApiManagement/service/namedValues"
      apiVersion = "2024-05-01"
      name       = "[concat(parameters('apiManagementName'), '/${local.function_key_named_value}')]"
      properties = {
        displayName = local.function_key_named_value
        secret      = true
        value       = "[listKeys(concat(parameters('functionAppId'), '/host/default'), '2024-11-01').functionKeys.default]"
      }
    }]
  })

  depends_on = [azurerm_role_assignment.function_storage]
}

# API Management Backend
resource "azurerm_api_management_backend" "main" {
  count = var.configure_api_backend ? 1 : 0

  name                = "functions-backend"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = module.apim_main.name
  protocol            = "http"
  url                 = "https://${azurerm_function_app_flex_consumption.main.default_hostname}/api"

  credentials {
    header = {
      "x-functions-key" = "{{${local.function_key_named_value}}}"
    }
  }

  depends_on = [azurerm_resource_group_template_deployment.gateway_key]
}

# API Management Policy
resource "azurerm_api_management_api_policy" "main" {
  count = var.configure_api_backend ? 1 : 0

  api_name            = azurerm_api_management_api.main[0].name
  api_management_name = module.apim_main.name
  resource_group_name = azurerm_resource_group.main.name

  xml_content = <<XML
<policies>
  <inbound>
    <base />
    <set-backend-service backend-id="${azurerm_api_management_backend.main[0].name}" />
    <rate-limit calls="${var.apim_rate_limit_calls}" renewal-period="${var.apim_rate_limit_period}" />
%{if length(var.cors_allowed_origins) > 0~}
    <cors allow-credentials="false">
      <allowed-origins>
        ${join("\n        ", [for origin in var.cors_allowed_origins : "<origin>${replace(replace(replace(origin, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")}</origin>"])}
      </allowed-origins>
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
%{endif~}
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
