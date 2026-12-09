# ---------------------------------------------------------------------------
# Azure Functions — RAG orchestrator (optional)
# ---------------------------------------------------------------------------

resource "azurerm_service_plan" "func" {
  count               = var.deploy_function_app ? 1 : 0
  name                = local.func_plan_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = var.function_app_sku
  tags                = local.common_tags
}

resource "azurerm_linux_function_app" "rag" {
  count                      = var.deploy_function_app ? 1 : 0
  name                       = local.func_app_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  service_plan_id            = azurerm_service_plan.func[0].id
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key
  tags                       = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }

  site_config {
    application_insights_key               = one(azurerm_application_insights.main[*].instrumentation_key)
    application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)

    application_stack {
      python_version = "3.11"
    }
  }

  app_settings = {
    OPENAI_ENDPOINT          = module.cognitive_openai.endpoint
    OPENAI_API_VERSION       = "2024-02-01"
    SEARCH_ENDPOINT          = "https://${nonsensitive(module.search_main.resource.name)}.search.windows.net"
    AZURE_CLIENT_ID          = azurerm_user_assigned_identity.main.client_id
    FUNCTIONS_WORKER_RUNTIME = "python"
    WEBSITE_RUN_FROM_PACKAGE = "1"
  }
}
