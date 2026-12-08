# ---------------------------------------------------------------------------
# Azure OpenAI — model deployments for agents
# ---------------------------------------------------------------------------

resource "azurerm_cognitive_account" "openai" {
  name                  = local.openai_name
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  kind                  = "OpenAI"
  sku_name              = var.openai_sku
  custom_subdomain_name = local.openai_name
  tags                  = local.common_tags
}

resource "azurerm_cognitive_deployment" "models" {
  for_each             = { for d in var.openai_deployments : d.name => d }
  name                 = each.value.name
  cognitive_account_id = azurerm_cognitive_account.openai.id

  model {
    format  = "OpenAI"
    name    = each.value.model
    version = each.value.version
  }

  scale {
    type     = "Standard"
    capacity = each.value.capacity
  }
}

resource "azurerm_role_assignment" "identity_openai" {
  scope                = azurerm_cognitive_account.openai.id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_monitor_diagnostic_setting" "openai" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-oai-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_cognitive_account.openai.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main.id, null)

  enabled_log {
    category = "Audit"
  }

  enabled_log {
    category = "RequestResponse"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Azure AI Search — grounding data for RAG agents
# ---------------------------------------------------------------------------

resource "azurerm_search_service" "main" {
  name                = local.ai_search_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.ai_search_sku
  tags                = local.common_tags
}

resource "azurerm_role_assignment" "identity_search_index" {
  scope                = azurerm_search_service.main.id
  role_definition_name = "Search Index Data Contributor"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_role_assignment" "identity_search_service" {
  scope                = azurerm_search_service.main.id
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
