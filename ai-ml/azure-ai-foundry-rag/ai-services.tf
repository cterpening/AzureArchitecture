# ---------------------------------------------------------------------------
# Azure OpenAI — LLM + embedding models for RAG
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

# ---------------------------------------------------------------------------
# Azure AI Search — vector + hybrid search index
# ---------------------------------------------------------------------------

resource "azurerm_search_service" "main" {
  name                = local.ai_search_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.ai_search_sku
  replica_count       = var.ai_search_replica_count
  partition_count     = var.ai_search_partition_count
  semantic_search_sku = var.semantic_search_sku
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "search" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-srch-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_search_service.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "OperationLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
