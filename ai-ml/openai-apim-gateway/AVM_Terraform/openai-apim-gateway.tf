# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                      = substr("kv-${var.project_name}-${local.resource_suffix}", 0, 24)
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "standard"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

resource "azurerm_role_assignment" "deployer_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = "oai-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location              = var.openai_location
  kind                  = "OpenAI"
  sku_name              = "S0"
  custom_subdomain_name = "oai-${var.project_name}-${var.environment}-${local.resource_suffix}"
  tags                  = local.common_tags
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  network_acls = {
    default_action = "Allow"
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_cognitive_deployment" "gpt4" {
  name                 = "gpt-4o"
  cognitive_account_id = module.cognitive_openai.resource_id

  model {
    format  = "OpenAI"
    name    = "gpt-4o"
    version = "2024-11-20"
  }

  sku {
    name     = "Standard"
    capacity = var.openai_capacity_tpm
  }
}

resource "azurerm_api_management" "main" {
  name                = "apim-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  publisher_name      = var.apim_publisher_name
  publisher_email     = var.apim_publisher_email
  sku_name            = var.apim_sku
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_api_management_named_value" "openai_endpoint" {
  name                = "openai-endpoint"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = azurerm_api_management.main.name
  display_name        = "openai-endpoint"
  value               = module.cognitive_openai.endpoint
  secret              = false
}

resource "azurerm_api_management_named_value" "openai_key" {
  name                = "openai-api-key"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = azurerm_api_management.main.name
  display_name        = "openai-api-key"
  secret              = true

  depends_on = [azurerm_role_assignment.apim_kv]
  value_from_key_vault {
    secret_id = azurerm_key_vault_secret.openai_key.versionless_id
  }
}

resource "azurerm_key_vault_secret" "openai_key" {
  name         = "openai-api-key"
  value        = module.cognitive_openai.primary_access_key
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.deployer_kv]
}

resource "azurerm_role_assignment" "apim_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_api_management.main.identity[0].principal_id
}

resource "azurerm_api_management_api" "openai" {
  name                  = "azure-openai"
  resource_group_name   = azurerm_resource_group.main.name
  api_management_name   = azurerm_api_management.main.name
  revision              = "1"
  subscription_required = true
  display_name          = "Azure OpenAI API"
  path                  = "openai"
  protocols             = ["https"]
  service_url           = "${trimsuffix(module.cognitive_openai.endpoint, "/")}/openai"
}

resource "azurerm_api_management_api_policy" "token_limit" {
  api_name            = azurerm_api_management_api.openai.name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name

  xml_content = replace(file("${path.module}/../gateway-policy.xml"), "__TOKEN_LIMIT__", tostring(var.token_limit_per_minute))
  depends_on  = [azurerm_api_management_named_value.openai_key]
}

resource "azurerm_api_management_api_operation" "chat" {
  operation_id        = "chatcompletions_create"
  api_name            = azurerm_api_management_api.openai.name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  display_name        = "Create chat completion"
  method              = "POST"
  url_template        = "/deployments/{deployment-id}/chat/completions"

  template_parameter {
    name     = "deployment-id"
    type     = "string"
    required = true
  }
  request {
    query_parameter {
      name     = "api-version"
      type     = "string"
      required = true
    }
  }
  depends_on = [azurerm_api_management_api_policy.token_limit]
}
