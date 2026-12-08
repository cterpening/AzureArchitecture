# ============================================================================
# Function Apps Resources
# ============================================================================

# App Service Plan for Function Apps
resource "azurerm_service_plan" "main" {
  name                = "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.function_plan_sku

  tags = local.common_tags
}

# Function App - Event Grid Processor
resource "azurerm_linux_function_app" "eventgrid_processor" {
  name                       = "func-eg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = azurerm_service_plan.main.id
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key

  site_config {
    application_stack {
      dotnet_version              = "8.0"
      use_dotnet_isolated_runtime = true
    }

    application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)
    application_insights_key               = one(azurerm_application_insights.main[*].instrumentation_key)
  }

  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"                      = "dotnet-isolated"
    "EventGridTopicEndpoint"                        = azurerm_eventgrid_topic.main.endpoint
    "ServiceBusConnection__fullyQualifiedNamespace" = "${azurerm_servicebus_namespace.main.name}.servicebus.windows.net"
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

# Function App - Service Bus Processor
resource "azurerm_linux_function_app" "servicebus_processor" {
  name                       = "func-sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = azurerm_service_plan.main.id
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key

  site_config {
    application_stack {
      dotnet_version              = "8.0"
      use_dotnet_isolated_runtime = true
    }

    application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)
    application_insights_key               = one(azurerm_application_insights.main[*].instrumentation_key)
  }

  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"                      = "dotnet-isolated"
    "ServiceBusConnection__fullyQualifiedNamespace" = "${azurerm_servicebus_namespace.main.name}.servicebus.windows.net"
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}