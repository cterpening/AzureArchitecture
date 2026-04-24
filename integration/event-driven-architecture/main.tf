terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}

# Random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  common_tags = merge(
    var.tags,
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
      Project     = var.project_name
    }
  )
}

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local_tags
}

# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Application Insights
resource "azurerm_application_insights" "main" {
  name                = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = local.common_tags
}

# Storage Account for Functions and Event Archive
resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${var.environment}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = var.storage_replication_type
  min_tls_version          = "TLS1_2"
  
  blob_properties {
    versioning_enabled = true
    
    delete_retention_policy {
      days = 7
    }
  }
  
  tags = local.common_tags
}

# Storage Container for Event Archive
resource "azurerm_storage_container" "event_archive" {
  count                 = var.enable_event_archive ? 1 : 0
  name                  = "event-archive"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

# Storage Container for Event Grid Dead-letter
resource "azurerm_storage_container" "deadletter" {
  name                  = "eventgrid-deadletter"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

# Event Grid Topic
resource "azurerm_eventgrid_topic" "main" {
  name                = "evgt-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  input_schema        = "CloudEventSchemaV1_0"
  
  identity {
    type = "SystemAssigned"
  }
  
  tags = local.common_tags
}

# Service Bus Namespace
resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = var.service_bus_sku
  capacity            = var.service_bus_sku == "Premium" ? var.service_bus_capacity : 0
  
  tags = local.common_tags
}

# Service Bus Topic - Orders
resource "azurerm_servicebus_topic" "orders" {
  name         = "orders"
  namespace_id = azurerm_servicebus_namespace.main.id
  
  enable_partitioning = var.service_bus_sku == "Standard" ? true : false
  max_size_in_megabytes = var.service_bus_sku == "Premium" ? 5120 : 1024
  default_message_ttl   = "P14D" # 14 days
  duplicate_detection_history_time_window = "PT10M"
}

# Service Bus Subscription - Order Processor
resource "azurerm_servicebus_subscription" "order_processor" {
  name               = "order-processor"
  topic_id           = azurerm_servicebus_topic.orders.id
  max_delivery_count = 10
  lock_duration      = "PT5M"
  
  dead_lettering_on_message_expiration = true
  dead_lettering_on_filter_evaluation_error = true
}

# Service Bus Topic - Events
resource "azurerm_servicebus_topic" "events" {
  name         = "events"
  namespace_id = azurerm_servicebus_namespace.main.id
  
  enable_partitioning = var.service_bus_sku == "Standard" ? true : false
  max_size_in_megabytes = var.service_bus_sku == "Premium" ? 5120 : 1024
  default_message_ttl   = "P14D"
}

# Service Bus Subscription - Event Processor
resource "azurerm_servicebus_subscription" "event_processor" {
  name               = "event-processor"
  topic_id           = azurerm_servicebus_topic.events.id
  max_delivery_count = 10
  lock_duration      = "PT5M"
  
  dead_lettering_on_message_expiration = true
}

# Key Vault
resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
  
  enable_rbac_authorization = true
  
  tags = local.common_tags
}

# App Service Plan for Functions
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
    
    application_insights_connection_string = azurerm_application_insights.main.connection_string
    application_insights_key               = azurerm_application_insights.main.instrumentation_key
  }
  
  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"       = "dotnet-isolated"
    "EventGridTopicEndpoint"         = azurerm_eventgrid_topic.main.endpoint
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
    
    application_insights_connection_string = azurerm_application_insights.main.connection_string
    application_insights_key               = azurerm_application_insights.main.instrumentation_key
  }
  
  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"       = "dotnet-isolated"
    "ServiceBusConnection__fullyQualifiedNamespace" = "${azurerm_servicebus_namespace.main.name}.servicebus.windows.net"
  }
  
  identity {
    type = "SystemAssigned"
  }
  
  tags = local.common_tags
}

# Logic App (if enabled)
resource "azurerm_logic_app_workflow" "main" {
  count               = var.enable_logic_apps ? 1 : 0
  name                = "logic-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  
  identity {
    type = "SystemAssigned"
  }
  
  tags = local.common_tags
}

# Event Grid Subscription - Archive to Storage
resource "azurerm_eventgrid_event_subscription" "archive" {
  count = var.enable_event_archive ? 1 : 0
  name  = "archive-subscription"
  scope = azurerm_eventgrid_topic.main.id
  
  storage_blob_dead_letter_destination {
    storage_account_id          = azurerm_storage_account.main.id
    storage_blob_container_name = azurerm_storage_container.deadletter.name
  }
  
  azure_function_endpoint {
    function_id                       = "${azurerm_linux_function_app.eventgrid_processor.id}/functions/ArchiveEvent"
    max_events_per_batch              = 1
    preferred_batch_size_in_kilobytes = 64
  }
  
  retry_policy {
    max_delivery_attempts = 30
    event_time_to_live    = 1440 # 24 hours
  }
}

# Event Grid Subscription - Route to Service Bus
resource "azurerm_eventgrid_event_subscription" "servicebus" {
  name  = "servicebus-subscription"
  scope = azurerm_eventgrid_topic.main.id
  
  service_bus_topic_endpoint_id = azurerm_servicebus_topic.events.id
  
  storage_blob_dead_letter_destination {
    storage_account_id          = azurerm_storage_account.main.id
    storage_blob_container_name = azurerm_storage_container.deadletter.name
  }
  
  retry_policy {
    max_delivery_attempts = 30
    event_time_to_live    = 1440
  }
}

# RBAC - Event Grid Data Sender for Event Grid Processor Function
resource "azurerm_role_assignment" "eventgrid_sender" {
  scope                = azurerm_eventgrid_topic.main.id
  role_definition_name = "EventGrid Data Sender"
  principal_id         = azurerm_linux_function_app.eventgrid_processor.identity[0].principal_id
}

# RBAC - Service Bus Data Owner for Event Grid Processor Function
resource "azurerm_role_assignment" "servicebus_owner_eg" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_linux_function_app.eventgrid_processor.identity[0].principal_id
}

# RBAC - Service Bus Data Owner for Service Bus Processor Function
resource "azurerm_role_assignment" "servicebus_owner_sb" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_linux_function_app.servicebus_processor.identity[0].principal_id
}

# RBAC - Storage Blob Data Contributor for Event Grid Processor Function
resource "azurerm_role_assignment" "storage_contributor" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_function_app.eventgrid_processor.identity[0].principal_id
}

# RBAC - Key Vault Secrets User for Functions
resource "azurerm_role_assignment" "keyvault_secrets_eg" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_function_app.eventgrid_processor.identity[0].principal_id
}

resource "azurerm_role_assignment" "keyvault_secrets_sb" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_function_app.servicebus_processor.identity[0].principal_id
}

# RBAC - Logic App (if enabled)
resource "azurerm_role_assignment" "logic_app_servicebus" {
  count                = var.enable_logic_apps ? 1 : 0
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_logic_app_workflow.main[0].identity[0].principal_id
}

# Store Event Grid Key in Key Vault
resource "azurerm_key_vault_secret" "eventgrid_key" {
  name         = "EventGridKey"
  value        = azurerm_eventgrid_topic.main.primary_access_key
  key_vault_id = azurerm_key_vault.main.id
  
  depends_on = [
    azurerm_role_assignment.keyvault_secrets_eg,
    azurerm_role_assignment.keyvault_secrets_sb
  ]
}

# Store Service Bus Connection String in Key Vault
resource "azurerm_key_vault_secret" "servicebus_connection" {
  name         = "ServiceBusConnectionString"
  value        = azurerm_servicebus_namespace.main.default_primary_connection_string
  key_vault_id = azurerm_key_vault.main.id
  
  depends_on = [
    azurerm_role_assignment.keyvault_secrets_eg,
    azurerm_role_assignment.keyvault_secrets_sb
  ]
}

# Data source for current client config
data "azurerm_client_config" "current" {}