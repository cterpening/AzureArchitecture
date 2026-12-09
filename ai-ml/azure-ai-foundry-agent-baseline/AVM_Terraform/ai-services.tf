# ---------------------------------------------------------------------------
# Azure OpenAI — model deployments for agents
# ---------------------------------------------------------------------------

module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = local.openai_name
  location              = azurerm_resource_group.main.location
  kind                  = "OpenAI"
  sku_name              = var.openai_sku
  custom_subdomain_name = local.openai_name
  tags                  = local.common_tags
  parent_id             = azurerm_resource_group.main.id
  enable_telemetry      = var.enable_avm_telemetry
}

resource "azurerm_cognitive_deployment" "models" {
  for_each             = { for d in var.openai_deployments : d.name => d }
  name                 = each.value.name
  cognitive_account_id = module.cognitive_openai.resource_id

  model {
    format  = "OpenAI"
    name    = each.value.model
    version = each.value.version
  }

  sku {
    name     = "Standard"
    capacity = each.value.capacity
  }
}

resource "azurerm_role_assignment" "identity_openai" {
  scope                = module.cognitive_openai.resource_id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_monitor_diagnostic_setting" "openai" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-oai-${var.project_name}-${var.environment}"
  target_resource_id         = module.cognitive_openai.resource_id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main.id, null)

  enabled_log {
    category = "Audit"
  }

  enabled_log {
    category = "RequestResponse"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}

# ---------------------------------------------------------------------------
# Azure AI Search — grounding data for RAG agents
# ---------------------------------------------------------------------------

module "search_main" {
  source  = "Azure/avm-res-search-searchservice/azurerm"
  version = "0.4.0"

  name                = local.ai_search_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.ai_search_sku
  tags                = local.common_tags
  enable_telemetry    = var.enable_avm_telemetry
}

resource "azurerm_role_assignment" "identity_search_index" {
  scope                = module.search_main.resource_id
  role_definition_name = "Search Index Data Contributor"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_role_assignment" "identity_search_service" {
  scope                = module.search_main.resource_id
  role_definition_name = "Search Service Contributor"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

# ---------------------------------------------------------------------------
# Azure Container Registry (optional) — custom agent container images
# ---------------------------------------------------------------------------

resource "azurerm_container_registry" "main" {
  count               = var.enable_acr ? 1 : 0
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.common_tags
}
