###############################################################################
# Storage Account (required by Azure Functions runtime)
###############################################################################
resource "azurerm_storage_account" "main" {
  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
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
module "plan_main" {
  source  = "Azure/avm-res-web-serverfarm/azurerm"
  version = "2.1.0"

  name                   = local.func_plan_name
  location               = azurerm_resource_group.main.location
  os_type                = "Linux"
  sku_name               = "Y1"
  tags                   = local.tags
  parent_id              = azurerm_resource_group.main.id
  worker_count           = 1
  zone_balancing_enabled = false
  enable_telemetry       = var.enable_avm_telemetry
}

###############################################################################
# Azure Function App (Durable Functions host)
###############################################################################
module "function_main" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                       = local.func_app_name
  location                   = azurerm_resource_group.main.location
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key
  https_only                 = true
  tags                       = local.tags
  app_settings = merge({
    "FUNCTIONS_EXTENSION_VERSION" = "~4"
    "FUNCTIONS_WORKER_RUNTIME"    = "python"
    "AzureWebJobsFeatureFlags"    = "EnableWorkerIndexing"
    "DURABLE_TASK_HUB_NAME"       = "DurableFanOutHub"
    }, local.classify ? {
    "CLASSIFIER_ID"                        = var.document_classifier_id
    "CLASSIFIER_ENDPOINT"                  = module.cognitive_classifier[0].endpoint
    "DOCUMENT_BLOB_ENDPOINT"               = azurerm_storage_account.main.primary_blob_endpoint
    "MANIFEST_ENDPOINT"                    = azurerm_cosmosdb_account.metadata[0].endpoint
    "ClassifyBus__fullyQualifiedNamespace" = "${azurerm_servicebus_namespace.documents[0].name}.servicebus.windows.net"
  } : {})
  application_insights_key               = azurerm_application_insights.main.instrumentation_key
  application_insights_connection_string = azurerm_application_insights.main.connection_string
  site_config = {
    application_stack = {
      python_version = "3.11"
    }
  }
  managed_identities = {
    system_assigned = true
  }
  kind                                     = "functionapp"
  os_type                                  = "Linux"
  public_network_access_enabled            = true
  ftp_publish_basic_authentication_enabled = true
  parent_id                                = azurerm_resource_group.main.id
  service_plan_resource_id                 = module.plan_main.resource_id
  enable_telemetry                         = var.enable_avm_telemetry
}
