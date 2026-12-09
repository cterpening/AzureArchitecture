provider "azapi" {}

locals {
  http_log_settings = jsondecode(file("${path.module}/../http-log-settings.json"))
  message_capture   = { messages = "all", maxSizeInBytes = 4096 }
  llm_log_settings = merge(
    { logs = "enabled" },
    var.capture_message_content ? { requests = local.message_capture, responses = local.message_capture } : {}
  )
  saved_queries = {
    usage          = "Token usage by APIM subscription and model"
    gateway-health = "Gateway throttling and latency"
  }
}

resource "azapi_resource" "monitor_logger" {
  count     = var.enable_monitoring ? 1 : 0
  type      = "Microsoft.ApiManagement/service/loggers@2024-05-01"
  name      = "azuremonitor"
  parent_id = azurerm_api_management.main.id
  body = jsonencode({
    properties = { loggerType = "azureMonitor", isBuffered = false }
  })
  schema_validation_enabled = false
}

resource "azapi_resource" "llm_diagnostic" {
  count     = var.enable_monitoring ? 1 : 0
  type      = "Microsoft.ApiManagement/service/apis/diagnostics@2025-03-01-preview"
  name      = "azuremonitor"
  parent_id = azurerm_api_management_api.openai.id
  # AzureRM 3.x does not expose largeLanguageModel on API diagnostics.
  schema_validation_enabled = false
  body = jsonencode({
    properties = {
      loggerId           = azapi_resource.monitor_logger[0].id
      alwaysLog          = "allErrors"
      verbosity          = "information"
      logClientIp        = false
      sampling           = { samplingType = "fixed", percentage = 100 }
      frontend           = local.http_log_settings
      backend            = local.http_log_settings
      largeLanguageModel = local.llm_log_settings
    }
  })
}

resource "azurerm_log_analytics_saved_search" "gateway" {
  for_each                   = var.enable_monitoring ? local.saved_queries : {}
  name                       = "openai-${each.key}"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
  category                   = "OpenAI gateway"
  display_name               = each.value
  query                      = file("${path.module}/../queries/${each.key}.kql")
}
