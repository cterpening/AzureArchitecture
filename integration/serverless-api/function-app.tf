# App Service Plan for Functions
resource "azurerm_service_plan" "main" {
  name                = "${var.resource_prefix}-asp-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.function_app_plan_sku
  tags                = var.tags
}

# Function App
resource "azurerm_linux_function_app" "main" {
  name                       = "${var.resource_prefix}-func-${random_string.suffix.result}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = azurerm_service_plan.main.id
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key
  https_only                 = true
  tags                       = var.tags

  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on                              = var.function_app_always_on
    application_insights_key               = azurerm_application_insights.main.instrumentation_key
    application_insights_connection_string = azurerm_application_insights.main.connection_string

    application_stack {
      dotnet_version              = var.dotnet_version
      use_dotnet_isolated_runtime = true
    }

    cors {
      allowed_origins = var.cors_allowed_origins
    }
  }

  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"       = "dotnet-isolated"
    "WEBSITE_RUN_FROM_PACKAGE"       = "1"
    "ASPNETCORE_ENVIRONMENT"         = var.environment
    "CosmosDbEndpoint"               = var.enable_cosmos_db ? azurerm_cosmosdb_account.main[0].endpoint : ""
    "CosmosDbDatabaseName"           = var.cosmos_database_name
    "CosmosDbContainerName"          = var.cosmos_container_name
  }
}