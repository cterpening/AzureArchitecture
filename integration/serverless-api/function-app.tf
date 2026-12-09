# App Service Plan for Functions
resource "azurerm_service_plan" "flex" {
  name                = "${var.resource_prefix}-flex-plan-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.function_app_plan_sku
  tags                = var.tags
}

# Flex Consumption requires a new Linux app and plan when migrating from Y1.
resource "azurerm_function_app_flex_consumption" "main" {
  name                        = "${var.resource_prefix}-flex-${random_string.suffix.result}"
  location                    = azurerm_resource_group.main.location
  resource_group_name         = azurerm_resource_group.main.name
  service_plan_id             = azurerm_service_plan.flex.id
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.main.primary_blob_endpoint}${azurerm_storage_container.deployments.name}"
  storage_authentication_type = "SystemAssignedIdentity"
  runtime_name                = "dotnet-isolated"
  runtime_version             = var.dotnet_version
  maximum_instance_count      = 100
  instance_memory_in_mb       = 2048
  https_only                  = true
  tags                        = var.tags

  identity {
    type = "SystemAssigned"
  }

  dynamic "always_ready" {
    for_each = var.function_app_always_on ? [1] : []
    content {
      name           = "http"
      instance_count = 1
    }
  }

  site_config {
    application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)

    dynamic "cors" {
      for_each = length(var.cors_allowed_origins) > 0 ? [1] : []
      content {
        allowed_origins = var.cors_allowed_origins
      }
    }
  }

  app_settings = {
    # AzureRM 4.58 otherwise inserts a key-based host connection when using identity.
    AzureWebJobsStorage              = ""
    AzureWebJobsStorage__accountName = azurerm_storage_account.main.name
    AZURE_FUNCTIONS_ENVIRONMENT      = local.environment
    ASPNETCORE_ENVIRONMENT           = local.environment
    CosmosDbEndpoint                 = var.enable_cosmos_db ? azurerm_cosmosdb_account.main[0].endpoint : ""
    CosmosDbDatabaseName             = var.cosmos_database_name
    CosmosDbContainerName            = var.cosmos_container_name
  }
}
