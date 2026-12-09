mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
      object_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "azapi" {}
mock_provider "random" {}

override_resource {
  target          = azurerm_cognitive_account.openai
  override_during = plan
  values = {
    endpoint = "https://lab.openai.azure.com/"
    id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-openai-apim-gateway-dev/providers/Microsoft.CognitiveServices/accounts/lab"
  }
}
override_resource {
  target          = azapi_resource.monitor_logger
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-openai-apim-gateway-dev/providers/Microsoft.ApiManagement/service/lab/loggers/azuremonitor" }
}
variables {
  project_name    = "aigwlab"
  resource_suffix = "lab001"
}

run "token_metadata_without_message_content" {
  command = plan

  assert {
    condition = (
      azurerm_api_management_api.openai.path == "openai" && azurerm_api_management_api.openai.subscription_required &&
      azurerm_api_management_api.openai.service_url == "https://lab.openai.azure.com/openai" &&
      azurerm_api_management_api_operation.chat.url_template == "/deployments/{deployment-id}/chat/completions" &&
      azurerm_api_management_api_operation.chat.method == "POST" &&
      azurerm_api_management_api_operation.chat.template_parameter[0].name == "deployment-id" &&
      azurerm_api_management_api_operation.chat.request[0].query_parameter[0].name == "api-version" &&
      azurerm_api_management_api_policy.token_limit.xml_content == replace(file("gateway-policy.xml"), "__TOKEN_LIMIT__", "10000") &&
      azurerm_api_management_named_value.openai_key.secret && azurerm_role_assignment.apim_kv.role_definition_name == "Key Vault Secrets User"
    )
    error_message = "Preserve the subscription-authenticated OpenAI route, operation, backend and shared policy."
  }
  assert {
    condition = (
      azurerm_monitor_diagnostic_setting.apim_diag[0].log_analytics_destination_type == "Dedicated" &&
      toset([for l in azurerm_monitor_diagnostic_setting.apim_diag[0].enabled_log : l.category]) == toset(["GatewayLogs", "GatewayLlmLogs"]) &&
      jsondecode(azapi_resource.llm_diagnostic[0].body).properties.largeLanguageModel == { logs = "enabled" } &&
      jsondecode(azapi_resource.llm_diagnostic[0].body).properties.sampling.percentage == 100 &&
      jsondecode(azapi_resource.llm_diagnostic[0].body).properties.loggerId == azapi_resource.monitor_logger[0].id &&
      alltrue([for direction in ["frontend", "backend"] :
        alltrue([for flow in ["request", "response"] :
          jsondecode(azapi_resource.llm_diagnostic[0].body).properties[direction][flow].body.bytes == 0 &&
          length(jsondecode(azapi_resource.llm_diagnostic[0].body).properties[direction][flow].headers) == 0
        ])
      ]) &&
      toset(keys(azurerm_log_analytics_saved_search.gateway)) == toset(["usage", "gateway-health"]) &&
      azurerm_log_analytics_saved_search.gateway["usage"].query == file("queries/usage.kql")
    )
    error_message = "Default logging must collect resource-specific gateway and usage records without content capture."
  }
}

run "approved_bounded_content_audit" {
  command = plan
  variables {
    capture_message_content = true
    token_limit_per_minute  = 2500
    log_retention_days      = 90
  }
  assert {
    condition = (
      alltrue([for flow in ["requests", "responses"] :
        jsondecode(azapi_resource.llm_diagnostic[0].body).properties.largeLanguageModel[flow] == { messages = "all", maxSizeInBytes = 4096 }
      ]) && azurerm_log_analytics_workspace.main[0].retention_in_days == 90 &&
      azurerm_api_management_api_policy.token_limit.xml_content == replace(file("gateway-policy.xml"), "__TOKEN_LIMIT__", "2500")
    )
    error_message = "Content auditing requires opt-in and caps both directions; the requested token limit and retention must apply."
  }
}

run "monitoring_off_gateway_still_serves" {
  command = plan
  variables {
    enable_monitoring       = false
    capture_message_content = true
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_application_insights.main) == 0 &&
      length(azapi_resource.monitor_logger) == 0 && length(azapi_resource.llm_diagnostic) == 0 &&
      length(azurerm_monitor_diagnostic_setting.apim_diag) == 0 && length(azurerm_monitor_diagnostic_setting.openai_diag) == 0 &&
      length(azurerm_log_analytics_saved_search.gateway) == 0 && azurerm_api_management_api_operation.chat.operation_id == "chatcompletions_create" &&
      azurerm_api_management_api_policy.token_limit.xml_content == replace(file("gateway-policy.xml"), "__TOKEN_LIMIT__", "10000")
    )
    error_message = "Opt-out must remove telemetry while keeping the authenticated, throttled chat operation."
  }
}
