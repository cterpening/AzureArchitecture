locals {
  worker_runtime = var.function_app_runtime == "dotnet" ? "dotnet-isolated" : var.function_app_runtime
}

moved {
  from = azurerm_service_plan.main[0]
  to   = azurerm_service_plan.main
}

# App Service Plan (for Premium or Dedicated plans)
resource "azurerm_service_plan" "main" {
  name                = local.app_service_plan_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.function_app_sku

  worker_count                 = var.function_app_worker_count
  maximum_elastic_worker_count = var.function_app_plan_type == "Premium" ? var.maximum_elastic_worker_count : null

  tags = local.common_tags
}

# Linux Function App
resource "azurerm_linux_function_app" "main" {
  name                       = local.function_app_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = azurerm_service_plan.main.id
  storage_account_name       = azurerm_storage_account.function.name
  storage_account_access_key = azurerm_storage_account.function.primary_access_key

  site_config {
    application_insights_key               = var.enable_application_insights ? azurerm_application_insights.main[0].instrumentation_key : null
    application_insights_connection_string = var.enable_application_insights ? azurerm_application_insights.main[0].connection_string : null

    application_stack {
      dotnet_version              = local.worker_runtime == "dotnet-isolated" ? var.function_app_runtime_version : null
      use_dotnet_isolated_runtime = local.worker_runtime == "dotnet-isolated" ? true : null
      node_version                = var.function_app_runtime == "node" ? var.function_app_runtime_version : null
      python_version              = var.function_app_runtime == "python" ? var.function_app_runtime_version : null
      java_version                = var.function_app_runtime == "java" ? var.function_app_runtime_version : null
    }

    # Performance and scaling settings
    always_on         = true
    use_32_bit_worker = false
    ftps_state        = "FtpsOnly"
    http2_enabled     = true

    # CORS settings (adjust as needed)
    cors {
      allowed_origins = ["https://portal.azure.com"]
    }
  }

  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME" = local.worker_runtime
    "WEBSITE_RUN_FROM_PACKAGE" = "1"
    "EventHubConnection"       = azurerm_eventhub_authorization_rule.function_listen.primary_connection_string
    "EventHubName"             = azurerm_eventhub.main.name
    "StorageConnection"        = azurerm_storage_account.function.primary_connection_string
    "EVENTHUB_PARTITION_COUNT" = var.eventhub_partition_count

    # Performance tuning settings
    "WEBSITE_CONTENTAZUREFILECONNECTIONSTRING" = azurerm_storage_account.function.primary_connection_string
    "WEBSITE_CONTENTSHARE"                     = lower(local.function_app_name)

    # Scale settings for Event Hubs trigger
    "EVENTHUB_MAX_BATCH_SIZE"             = "100"
    "EVENTHUB_PREFETCH_COUNT"             = "300"
    "EVENTHUB_BATCH_CHECKPOINT_FREQUENCY" = "1"
  }

  dynamic "identity" {
    for_each = var.enable_managed_identity ? [1] : []
    content {
      type = "SystemAssigned"
    }
  }

  tags = local.common_tags
}
