###############################################################################
# Storage Account (required by Azure Functions runtime)
###############################################################################
resource "azurerm_storage_account" "main" {
  name                            = local.storage_account_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags
}

###############################################################################
# Log Analytics Workspace
###############################################################################

###############################################################################
# Application Insights
###############################################################################
resource "azurerm_application_insights" "main" {
  name                = local.app_insights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = one(azurerm_log_analytics_workspace.main[*].id)
  application_type    = "web"
  tags                = local.tags
}

###############################################################################
# Consumption Plan (Serverless)
###############################################################################
resource "azurerm_service_plan" "main" {
  name                = local.func_plan_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "Y1" # Consumption
  tags                = local.tags
}

###############################################################################
# Azure Function App (Durable Functions host)
###############################################################################
resource "azurerm_linux_function_app" "main" {
  name                       = local.func_app_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = azurerm_service_plan.main.id
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key
  https_only                 = true
  tags                       = local.tags

  identity {
    type = "SystemAssigned"
  }

  site_config {
    application_insights_key               = azurerm_application_insights.main.instrumentation_key
    application_insights_connection_string = azurerm_application_insights.main.connection_string

    application_stack {
      python_version = "3.11"
    }
  }

  app_settings = merge({
    "FUNCTIONS_EXTENSION_VERSION" = "~4"
    "FUNCTIONS_WORKER_RUNTIME"    = "python"
    "AzureWebJobsFeatureFlags"    = "EnableWorkerIndexing"
    "DURABLE_TASK_HUB_NAME"       = "DurableFanOutHub"
    }, local.classify ? {
    "CLASSIFIER_ID"                        = var.document_classifier_id
    "CLASSIFIER_ENDPOINT"                  = azurerm_cognitive_account.classifier[0].endpoint
    "DOCUMENT_BLOB_ENDPOINT"               = azurerm_storage_account.main.primary_blob_endpoint
    "MANIFEST_ENDPOINT"                    = azurerm_cosmosdb_account.metadata[0].endpoint
    "ClassifyBus__fullyQualifiedNamespace" = "${azurerm_servicebus_namespace.documents[0].name}.servicebus.windows.net"
  } : {})
}
