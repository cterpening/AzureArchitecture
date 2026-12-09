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
      length(azurerm_cognitive_deployment.candidate) == 0 && length(azurerm_api_management_api_operation_policy.model_routing) == 0 &&
      length(azurerm_api_management_api.entra) == 0 && length(azurerm_role_assignment.apim_inference) == 0 &&
      azurerm_api_management_api.openai.path == "openai" && azurerm_api_management_api.openai.subscription_required &&
      azurerm_api_management_api.openai.service_url == "https://lab.openai.azure.com/openai" &&
      azurerm_api_management_api_operation.chat.url_template == "/deployments/{deployment-id}/chat/completions" &&
      azurerm_api_management_api_operation.chat.method == "POST" &&
      azurerm_api_management_api_operation.chat.template_parameter[0].name == "deployment-id" &&
      azurerm_api_management_api_operation.chat.request[0].query_parameter[0].name == "api-version" &&
      azurerm_api_management_api_policy.token_limit.xml_content == replace(file("../gateway-policy.xml"), "__TOKEN_LIMIT__", "10000") &&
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
      azurerm_log_analytics_saved_search.gateway["usage"].query == file("../queries/usage.kql")
    )
    error_message = "Default logging must collect resource-specific gateway and usage records without content capture."
  }
}

run "external_tenant_uses_separate_credential_boundary" {
  command = plan
  variables {
    external_entra = {
      tenant_id = "00000000-0000-0000-0000-000000000011"
      audience  = "00000000-0000-0000-0000-000000000022"
      client_id = "00000000-0000-0000-0000-000000000033"
    }
    token_limit_per_minute = 1800
  }
  assert {
    condition = (
      azurerm_api_management_api.openai.subscription_required &&
      !azurerm_api_management_api.entra[0].subscription_required &&
      azurerm_api_management_api.entra[0].path == "openai-entra" &&
      azurerm_api_management_api.entra[0].service_url == "https://lab.openai.azure.com/openai" &&
      azurerm_api_management_api_operation.entra_chat[0].url_template == "/deployments/gpt-4o/chat/completions" &&
      azurerm_role_assignment.apim_inference[0].role_definition_name == "Cognitive Services OpenAI User" &&
      azurerm_role_assignment.apim_inference[0].scope == azurerm_cognitive_account.openai.id &&
      azurerm_api_management_api_policy.entra[0].xml_content == replace(replace(replace(replace(
        file("../entra-policy.xml"), "__TENANT_ID__", var.external_entra.tenant_id), "__AUDIENCE__", var.external_entra.audience),
      "__CLIENT_ID__", var.external_entra.client_id), "__TOKEN_LIMIT__", "1800")
    )
    error_message = "The external tenant route needs its own trust policy and an account-scoped inference identity."
  }
}

run "reject_ambiguous_tenant" {
  command = plan
  variables {
    external_entra = {
      tenant_id = "common"
      audience  = "00000000-0000-0000-0000-000000000022"
      client_id = "00000000-0000-0000-0000-000000000033"
    }
  }
  expect_failures = [var.external_entra]
}


run "stage_without_switching_traffic" {
  command = plan
  variables {
    model_routing = {
      model_name             = "gpt-4o"
      model_version          = "2024-11-20"
      capacity_tpm_thousands = 5
      canary_subscription_id = "00000000-0000-0000-0000-000000000044"
    }
  }
  assert {
    condition = (
      azurerm_cognitive_deployment.candidate[0].name == "chat-candidate" &&
      azurerm_cognitive_deployment.candidate[0].cognitive_account_id == azurerm_cognitive_account.openai.id &&
      azurerm_cognitive_deployment.candidate[0].sku[0].name == "Standard" &&
      azurerm_cognitive_deployment.candidate[0].sku[0].capacity == 5 &&
      azurerm_api_management_api_operation_policy.model_routing[0].operation_id == azurerm_api_management_api_operation.chat.operation_id &&
      azurerm_api_management_api_operation_policy.model_routing[0].xml_content == replace(replace(file("../model-routing-policy.xml"),
      "__CANARY_ENABLED__", "false"), "__CANARY_SUBSCRIPTION__", var.model_routing.canary_subscription_id)
    )
    error_message = "Stage a regional deployment on the same account while all public traffic stays on the original alias."
  }
}

run "send_only_selected_subscription_to_candidate" {
  command = plan
  variables {
    model_routing = {
      model_name             = "gpt-5.1"
      model_version          = "2025-11-13"
      capacity_tpm_thousands = 10
      canary_subscription_id = "00000000-0000-0000-0000-000000000044"
      use_candidate          = true
    }
  }
  assert {
    condition = (
      azurerm_cognitive_deployment.candidate[0].model[0].name == var.model_routing.model_name &&
      azurerm_cognitive_deployment.candidate[0].model[0].version == var.model_routing.model_version &&
      azurerm_cognitive_deployment.gpt4.name == "gpt-4o" && azurerm_api_management_api.openai.subscription_required &&
      azurerm_api_management_api_operation_policy.model_routing[0].xml_content == replace(replace(file("../model-routing-policy.xml"),
      "__CANARY_ENABLED__", "true"), "__CANARY_SUBSCRIPTION__", var.model_routing.canary_subscription_id)
    )
    error_message = "Keep the original deployment and choose the configured alternate model via the authenticated subscription."
  }
}

run "reject_invalid_candidate_capacity" {
  command = plan
  variables {
    model_routing = {
      model_name             = "gpt-4o"
      model_version          = "2024-11-20"
      capacity_tpm_thousands = 0
      canary_subscription_id = "00000000-0000-0000-0000-000000000044"
    }
  }
  expect_failures = [var.model_routing]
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
      azurerm_api_management_api_policy.token_limit.xml_content == replace(file("../gateway-policy.xml"), "__TOKEN_LIMIT__", "2500")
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
      azurerm_api_management_api_policy.token_limit.xml_content == replace(file("../gateway-policy.xml"), "__TOKEN_LIMIT__", "10000")
    )
    error_message = "Opt-out must remove telemetry while keeping the authenticated, throttled chat operation."
  }
}
