variable "content_foundry_account" {
  description = "Existing same-resource-group Foundry account with the product-image-v1 analyzer. Enables the Python content processing workload on this host."
  type        = string
  default     = null
  validation {
    condition     = var.content_foundry_account == null || can(regex("^[a-zA-Z0-9][a-zA-Z0-9-]{1,62}[a-zA-Z0-9]$", var.content_foundry_account))
    error_message = "Supply the Foundry account's custom subdomain name."
  }
}

variable "content_mapping_deployment" {
  description = "Optional chat model deployment on the same Foundry account for PDF and WAV service intake."
  type        = string
  default     = ""
}

locals {
  content_settings = var.content_foundry_account == null ? {} : merge({
    CONTENT_FOUNDRY_URL = "https://${var.content_foundry_account}.cognitiveservices.azure.com"
    CONTENT_BLOB_URL    = azurerm_storage_account.main.primary_blob_endpoint
    CONTENT_TOPIC       = azurerm_storage_account.main.id
    CONTENT_COSMOS_URL  = "https://${local.storage_name}-cu.documents.azure.com:443/"
    }, var.content_mapping_deployment == "" ? {} : {
    CONTENT_MAPPING_DEPLOYMENT = var.content_mapping_deployment
    CONTENT_OPENAI_URL         = "https://${var.content_foundry_account}.openai.azure.com"
  })
}

resource "azurerm_resource_group_template_deployment" "content" {
  count               = var.content_foundry_account == null ? 0 : 1
  name                = "content-processing"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../examples/content-processing/deployment.json")
  parameters_content = jsonencode({
    location          = { value = var.location }
    storageName       = { value = azurerm_storage_account.main.name }
    foundryName       = { value = var.content_foundry_account }
    enableMapping     = { value = var.content_mapping_deployment != "" }
    workerPrincipalId = { value = azurerm_function_app_flex_consumption.main.identity[0].principal_id }
    tags              = { value = local.tags }
  })
  lifecycle {
    precondition {
      condition     = var.sci_storage_account_name == null
      error_message = "Use a separate host for the .NET carbon measurement application and the Python content worker."
    }
  }
}
