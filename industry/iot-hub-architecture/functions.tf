# ---------------------------------------------------------------------------
# Azure Functions — event-driven processing of telemetry and alerts
# ---------------------------------------------------------------------------

resource "azurerm_service_plan" "functions" {
  name                = "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.functions_sku

  tags = local.common_tags
}

resource "azurerm_linux_function_app" "main" {
  name                       = "func-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = azurerm_service_plan.functions.id
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key

  identity {
    type = "SystemAssigned"
  }

  app_settings = {
    # Event Hubs trigger — telemetry consumer group
    "EventHubConnectionString" = azurerm_eventhub_namespace.main.default_primary_connection_string
    "TelemetryEventHubName"    = azurerm_eventhub.telemetry.name
    "TelemetryConsumerGroup"   = azurerm_eventhub_consumer_group.functions.name
    "AlertsEventHubName"       = azurerm_eventhub.alerts.name

    # Cosmos DB output binding
    "CosmosDbConnectionString" = azurerm_cosmosdb_account.main.primary_sql_connection_string
    "CosmosDbDatabase"         = azurerm_cosmosdb_sql_database.iot.name
    "CosmosDbEventsContainer"  = azurerm_cosmosdb_sql_container.device_events.name

    # IoT Hub service client (for cloud-to-device commands)
    "IoTHubConnectionString" = "HostName=${azurerm_iothub.main.hostname};SharedAccessKeyName=iothubowner;SharedAccessKey=${azurerm_iothub.main.shared_access_policy[0].primary_key}"

    # Key Vault reference URI — secrets resolved at runtime
    "KeyVaultUri" = azurerm_key_vault.main.vault_uri

    # Application Insights
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = try(azurerm_application_insights.main[0].connection_string, null)
    "FUNCTIONS_WORKER_RUNTIME"              = "python"
    "AzureWebJobsStorage"                   = azurerm_storage_account.main.primary_connection_string
  }

  site_config {
    application_insights_connection_string = try(azurerm_application_insights.main[0].connection_string, null)
    application_insights_key               = try(azurerm_application_insights.main[0].instrumentation_key, null)

    application_stack {
      python_version = "3.11"
    }
  }

  tags = local.common_tags
}

# Diagnostic settings — Function App
resource "azurerm_monitor_diagnostic_setting" "functions" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-func-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_linux_function_app.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log { category = "FunctionAppLogs" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
