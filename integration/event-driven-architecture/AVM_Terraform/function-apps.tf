locals {
  processors = toset(["eg", "sb"])
}

resource "azurerm_service_plan" "flex" {
  for_each            = local.processors
  name                = "asp-flex-${each.key}-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.function_plan_sku
  tags                = local.common_tags
}

resource "azurerm_storage_container" "releases" {
  for_each              = local.processors
  name                  = "function-releases-${each.key}"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_function_app_flex_consumption" "eventgrid_processor" {
  name                        = "func-flex-eg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                    = azurerm_resource_group.main.location
  resource_group_name         = azurerm_resource_group.main.name
  service_plan_id             = azurerm_service_plan.flex["eg"].id
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.main.primary_blob_endpoint}${azurerm_storage_container.releases["eg"].name}"
  storage_authentication_type = "SystemAssignedIdentity"
  runtime_name                = "dotnet-isolated"
  runtime_version             = "11.0"
  maximum_instance_count      = 100
  instance_memory_in_mb       = 2048
  https_only                  = true

  site_config {
    application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)
  }

  app_settings = {
    AzureWebJobsStorage                           = ""
    AzureWebJobsStorage__accountName              = azurerm_storage_account.main.name
    ServiceBusConnection__fullyQualifiedNamespace = "${azurerm_servicebus_namespace.main.name}.servicebus.windows.net"
    EventGridTopicEndpoint                        = data.azurerm_eventgrid_topic.main_export.endpoint
    ArchiveBlobEndpoint                           = azurerm_storage_account.main.primary_blob_endpoint
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_function_app_flex_consumption" "servicebus_processor" {
  name                        = "func-flex-sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                    = azurerm_resource_group.main.location
  resource_group_name         = azurerm_resource_group.main.name
  service_plan_id             = azurerm_service_plan.flex["sb"].id
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.main.primary_blob_endpoint}${azurerm_storage_container.releases["sb"].name}"
  storage_authentication_type = "SystemAssignedIdentity"
  runtime_name                = "dotnet-isolated"
  runtime_version             = "11.0"
  maximum_instance_count      = 100
  instance_memory_in_mb       = 2048
  https_only                  = true

  site_config {
    application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)
  }

  app_settings = {
    AzureWebJobsStorage                           = ""
    AzureWebJobsStorage__accountName              = azurerm_storage_account.main.name
    ServiceBusConnection__fullyQualifiedNamespace = "${azurerm_servicebus_namespace.main.name}.servicebus.windows.net"
    OrderTopic                                    = azurerm_servicebus_topic.commands.name
    OrderSubscription                             = azurerm_servicebus_subscription.command_handler.name
    EventTopic                                    = azurerm_servicebus_topic.events.name
    EventSubscription                             = azurerm_servicebus_subscription.processor.name
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}
