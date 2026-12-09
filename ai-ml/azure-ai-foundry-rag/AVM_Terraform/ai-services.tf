# ---------------------------------------------------------------------------
# Azure OpenAI — LLM + embedding models for RAG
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

# ---------------------------------------------------------------------------
# Azure AI Search — vector + hybrid search index
# ---------------------------------------------------------------------------

module "search_main" {
  source  = "Azure/avm-res-search-searchservice/azurerm"
  version = "0.4.0"

  name                = local.ai_search_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.ai_search_sku
  replica_count       = var.ai_search_replica_count
  partition_count     = var.ai_search_partition_count
  semantic_search_sku = var.semantic_search_sku
  tags                = local.common_tags
  enable_telemetry    = var.enable_avm_telemetry
}

resource "azurerm_monitor_diagnostic_setting" "search" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-srch-${var.project_name}-${var.environment}"
  target_resource_id         = module.search_main.resource_id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "OperationLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
