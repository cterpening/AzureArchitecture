# App Service Plan
resource "azurerm_service_plan" "main" {
  name                = local.app_service_plan_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  os_type             = "Linux"
  sku_name            = var.app_service_sku

  tags = local.common_tags
}

# App Service for Chat Application
resource "azurerm_linux_web_app" "main" {
  name                = local.app_service_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  service_plan_id     = azurerm_service_plan.main.id

  https_only                    = true
  public_network_access_enabled = !var.enable_private_endpoints

  site_config {
    always_on = var.app_service_sku != "F1" && var.app_service_sku != "D1"

    application_stack {
      python_version = "3.11"
    }

    # Enable health check
    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 10

    # CORS configuration
    cors {
      allowed_origins = var.allowed_origins
    }

    # VNet integration
    vnet_route_all_enabled = var.enable_private_endpoints

    ftps_state = "FtpsOnly"
  }

  app_settings = merge({
    # Azure OpenAI Configuration
    "AZURE_OPENAI_ENDPOINT"             = azurerm_cognitive_account.openai.endpoint
    "AZURE_OPENAI_API_VERSION"          = "v1"
    "AZURE_OPENAI_DEPLOYMENT_NAME"      = azurerm_cognitive_deployment.gpt4.name
    "AZURE_OPENAI_MODEL_NAME"           = var.gpt_model_name
    "AZURE_OPENAI_EMBEDDING_DEPLOYMENT" = azurerm_cognitive_deployment.embedding.name

    # Azure Cognitive Search Configuration
    "AZURE_SEARCH_ENDPOINT"   = "https://${nonsensitive(module.search_main.resource.name)}.search.windows.net"
    "AZURE_SEARCH_INDEX_NAME" = "documents"

    # Cosmos DB Configuration
    "COSMOS_DB_ENDPOINT"           = azurerm_cosmosdb_account.main.endpoint
    "COSMOS_DB_DATABASE_NAME"      = azurerm_cosmosdb_sql_database.main.name
    "COSMOS_DB_SESSIONS_CONTAINER" = azurerm_cosmosdb_sql_container.sessions.name
    "COSMOS_DB_MESSAGES_CONTAINER" = azurerm_cosmosdb_sql_container.messages.name

    # Storage Configuration
    "AZURE_STORAGE_ACCOUNT_NAME"   = azurerm_storage_account.main.name
    "AZURE_STORAGE_CONTAINER_NAME" = azurerm_storage_container.documents.name

    # Application Insights
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = one(azurerm_application_insights.main[*].connection_string)

    # Content Safety (if enabled)
    "AZURE_CONTENT_SAFETY_ENDPOINT" = var.enable_content_safety ? azurerm_cognitive_account.content_safety[0].endpoint : ""
    "ENABLE_CONTENT_SAFETY"         = var.enable_content_safety ? "true" : "false"

    # Key Vault reference for secrets
    "AZURE_OPENAI_API_KEY" = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.openai_key.id})"
    "AZURE_SEARCH_API_KEY" = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.search_key.id})"
    "COSMOS_DB_KEY"        = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.cosmos_key.id})"
    "AZURE_STORAGE_KEY"    = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.storage_key.id})"

    # Chat Configuration
    "MAX_CONVERSATION_HISTORY" = "10"
    "MAX_TOKENS"               = "4096"
    "TEMPERATURE"              = "0.7"
    "TOP_P"                    = "0.95"

    # RAG Configuration
    "SEARCH_TOP_K"           = "5"
    "SEARCH_SCORE_THRESHOLD" = "0.7"
    "ENABLE_SEMANTIC_SEARCH" = var.enable_semantic_search ? "true" : "false"

    # Python specific
    "SCM_DO_BUILD_DURING_DEPLOYMENT" = "true"
    "ENABLE_ORYX_BUILD"              = "true"
    }, var.document_export_audience != "" ? {
    DOCUMENT_EXPORT_AUDIENCE      = var.document_export_audience
    DOCUMENT_EXPORT_TENANT_ID     = data.azurerm_client_config.current.tenant_id
    DOCUMENT_EXPORT_CONTAINER     = azurerm_storage_container.generated[0].name
    DOCUMENT_EXPORT_BLOB_ENDPOINT = azurerm_storage_account.main.primary_blob_endpoint
    DOCUMENT_EXPORT_MODEL_VERSION = var.gpt_model_version
  } : {})

  identity {
    type = "SystemAssigned"
  }

  # VNet integration (if enabled)
  virtual_network_subnet_id = var.enable_private_endpoints ? azurerm_subnet.app_service[0].id : null

  tags = local.common_tags
}

# Private Endpoint for App Service (if enabled)
resource "azurerm_private_endpoint" "app_service" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.app_service_name}-pe"
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints[0].id

  private_service_connection {
    name                           = "${local.app_service_name}-psc"
    private_connection_resource_id = azurerm_linux_web_app.main.id
    is_manual_connection           = false
    subresource_names              = ["sites"]
  }

  private_dns_zone_group {
    name                 = "app-service-dns-zone-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.app_service[0].id]
  }

  tags = local.common_tags
}

# Private DNS Zone for App Service (if enabled)
resource "azurerm_private_dns_zone" "app_service" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "privatelink.azurewebsites.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# Link Private DNS Zone to VNet
resource "azurerm_private_dns_zone_virtual_network_link" "app_service" {
  count                 = var.enable_private_endpoints ? 1 : 0
  name                  = "${local.app_service_name}-dns-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.app_service[0].name
  virtual_network_id    = azurerm_virtual_network.main[0].id
  tags                  = local.common_tags
}
