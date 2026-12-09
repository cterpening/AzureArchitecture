variable "model_routing" {
  description = "Optional candidate chat deployment in the same account and regional Standard SKU. The APIM subscription GUID selects its canary client."
  type = object({
    model_name             = string
    model_version          = string
    capacity_tpm_thousands = number
    canary_subscription_id = string
    use_candidate          = optional(bool, false)
  })
  default = null
  validation {
    condition = var.model_routing == null ? true : (
      can(regex("^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$", var.model_routing.canary_subscription_id)) &&
      length(trimspace(var.model_routing.model_name)) > 0 && length(trimspace(var.model_routing.model_version)) > 0 &&
      var.model_routing.capacity_tpm_thousands >= 1 && floor(var.model_routing.capacity_tpm_thousands) == var.model_routing.capacity_tpm_thousands
    )
    error_message = "Supply an APIM subscription GUID, model name and version, and positive whole-number capacity."
  }
}

resource "azurerm_api_management_api_operation_policy" "model_routing" {
  count               = var.model_routing == null ? 0 : 1
  api_name            = azurerm_api_management_api.openai.name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  operation_id        = azurerm_api_management_api_operation.chat.operation_id
  xml_content = replace(replace(file("${path.module}/../model-routing-policy.xml"),
    "__CANARY_ENABLED__", tostring(var.model_routing.use_candidate)),
  "__CANARY_SUBSCRIPTION__", lower(var.model_routing.canary_subscription_id))
}

resource "azurerm_cognitive_deployment" "candidate" {
  count                = var.model_routing == null ? 0 : 1
  name                 = "chat-candidate"
  cognitive_account_id = azurerm_cognitive_account.openai.id
  model {
    format  = "OpenAI"
    name    = var.model_routing.model_name
    version = var.model_routing.model_version
  }
  sku {
    name     = "Standard"
    capacity = var.model_routing.capacity_tpm_thousands
  }
  # Install the alias guard before the additional deployment becomes reachable.
  depends_on = [azurerm_api_management_api_operation_policy.model_routing, azurerm_cognitive_deployment.gpt4]
}
