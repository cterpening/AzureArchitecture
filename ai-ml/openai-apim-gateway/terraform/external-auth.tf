variable "external_entra" {
  description = "Optional external Entra tenant, gateway API application ID and authorized client application ID. Null leaves the separate /openai-entra route disabled."
  type = object({
    tenant_id = string
    audience  = string
    client_id = string
  })
  default = null
  validation {
    condition = var.external_entra == null ? true : alltrue([
      for value in [var.external_entra.tenant_id, var.external_entra.audience, var.external_entra.client_id] :
      can(regex("^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$", value))
    ])
    error_message = "Supply three GUIDs from the external tenant."
  }
}

resource "azurerm_role_assignment" "apim_inference" {
  count                = var.external_entra == null ? 0 : 1
  scope                = azurerm_cognitive_account.openai.id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = azurerm_api_management.main.identity[0].principal_id
}

resource "azurerm_api_management_api" "entra" {
  count                 = var.external_entra == null ? 0 : 1
  name                  = "azure-openai-entra"
  resource_group_name   = azurerm_resource_group.main.name
  api_management_name   = azurerm_api_management.main.name
  revision              = "1"
  subscription_required = false
  display_name          = "Azure OpenAI with external Entra authentication"
  path                  = "openai-entra"
  protocols             = ["https"]
  service_url           = "${trimsuffix(azurerm_cognitive_account.openai.endpoint, "/")}/openai"
}

locals {
  entra_policy = var.external_entra == null ? null : replace(replace(replace(replace(
    file("${path.module}/../entra-policy.xml"),
    "__TENANT_ID__", lower(var.external_entra.tenant_id)),
    "__AUDIENCE__", lower(var.external_entra.audience)),
    "__CLIENT_ID__", lower(var.external_entra.client_id)),
  "__TOKEN_LIMIT__", tostring(var.token_limit_per_minute))
}

resource "azurerm_api_management_api_policy" "entra" {
  count               = var.external_entra == null ? 0 : 1
  api_name            = azurerm_api_management_api.entra[0].name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  xml_content         = local.entra_policy
  depends_on          = [azurerm_role_assignment.apim_inference]
}

resource "azurerm_api_management_api_operation" "entra_chat" {
  count               = var.external_entra == null ? 0 : 1
  api_name            = azurerm_api_management_api.entra[0].name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  operation_id        = "chatcompletions_create"
  display_name        = "Create a chat completion with an application token"
  method              = "POST"
  url_template        = "/deployments/gpt-4o/chat/completions"
  request {
    query_parameter {
      name     = "api-version"
      type     = "string"
      required = true
    }
  }
  depends_on = [azurerm_api_management_api_policy.entra]
}
