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
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# Generate random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix     = random_string.suffix.result
  resource_group_name = var.resource_group_name != "" ? var.resource_group_name : "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # Resource names
  eventhub_namespace_name = "evhns-${var.project_name}-${var.environment}-${local.resource_suffix}"
  eventhub_name           = "evh-events-${var.environment}"
  storage_account_name    = "st${replace(var.project_name, "-", "")}${var.environment}${local.resource_suffix}"
  function_app_name       = "func-${var.project_name}-${var.environment}-${local.resource_suffix}"
  app_service_plan_name   = "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  app_insights_name       = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name      = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # Merge default and custom tags
  common_tags = merge(
    var.tags,
    {
      Environment = var.environment
      Project     = var.project_name
      ManagedBy   = "Terraform"
    }
  )
}

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# Log Analytics Workspace (for Application Insights)
resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_application_insights ? 1 : 0
  name                = local.log_analytics_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days
  tags                = local.common_tags
}

# Application Insights
resource "azurerm_application_insights" "main" {
  count               = var.enable_application_insights ? 1 : 0
  name                = local.app_insights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = local.common_tags
}

# Event Hubs Namespace
resource "azurerm_eventhub_namespace" "main" {
  name                     = local.eventhub_namespace_name
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  sku                      = var.eventhub_sku
  capacity                 = var.eventhub_capacity
  auto_inflate_enabled     = var.enable_auto_inflate
  maximum_throughput_units = var.enable_auto_inflate ? var.maximum_throughput_units : null
  zone_redundant           = var.eventhub_sku == "Premium" ? true : false

  tags = local.common_tags
}

# Event Hub
resource "azurerm_eventhub" "main" {
  name                = local.eventhub_name
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = var.eventhub_partition_count
  message_retention   = var.eventhub_message_retention
}

# Event Hub Authorization Rule for Function App
resource "azurerm_eventhub_authorization_rule" "function_listen" {
  name                = "function-listen-rule"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.main.name
  resource_group_name = azurerm_resource_group.main.name
  listen              = true
  send                = false
  manage              = false
}

# Storage Account for Function App
resource "azurerm_storage_account" "function" {
  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = var.storage_account_tier
  account_replication_type = var.storage_account_replication_type
  min_tls_version          = "TLS1_2"

  tags = local.common_tags
}

# Storage Container for checkpoints
resource "azurerm_storage_container" "checkpoints" {
  name                  = "eventhub-checkpoints"
  storage_account_name  = azurerm_storage_account.function.name
  container_access_type = "private"
}

# App Service Plan (for Premium or Dedicated plans)
resource "azurerm_service_plan" "main" {
  count               = var.function_app_plan_type != "Consumption" ? 1 : 0
  name                = local.app_service_plan_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.function_app_sku

  worker_count                 = var.function_app_worker_count
  maximum_elastic_worker_count = var.maximum_elastic_worker_count

  tags = local.common_tags
}

# Linux Function App
resource "azurerm_linux_function_app" "main" {
  name                       = local.function_app_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  service_plan_id            = var.function_app_plan_type != "Consumption" ? azurerm_service_plan.main[0].id : null
  storage_account_name       = azurerm_storage_account.function.name
  storage_account_access_key = azurerm_storage_account.function.primary_access_key

  site_config {
    application_insights_key               = var.enable_application_insights ? azurerm_application_insights.main[0].instrumentation_key : null
    application_insights_connection_string = var.enable_application_insights ? azurerm_application_insights.main[0].connection_string : null

    application_stack {
      dotnet_version = var.function_app_runtime == "dotnet" ? var.function_app_runtime_version : null
      node_version   = var.function_app_runtime == "node" ? var.function_app_runtime_version : null
      python_version = var.function_app_runtime == "python" ? var.function_app_runtime_version : null
      java_version   = var.function_app_runtime == "java" ? var.function_app_runtime_version : null
    }

    # Performance and scaling settings
    always_on         = var.function_app_plan_type != "Consumption"
    use_32_bit_worker = false
    ftps_state        = "FtpsOnly"
    http2_enabled     = true

    # CORS settings (adjust as needed)
    cors {
      allowed_origins = ["https://portal.azure.com"]
    }
  }

  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME" = var.function_app_runtime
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

  identity {
    type = var.enable_managed_identity ? "SystemAssigned" : null
  }

  tags = local.common_tags
}

# Diagnostic Settings for Event Hubs
resource "azurerm_monitor_diagnostic_setting" "eventhub" {
  count                      = var.enable_application_insights ? 1 : 0
  name                       = "eventhub-diagnostics"
  target_resource_id         = azurerm_eventhub_namespace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ArchiveLogs"
  }

  enabled_log {
    category = "OperationalLogs"
  }

  enabled_log {
    category = "AutoScaleLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Diagnostic Settings for Function App
resource "azurerm_monitor_diagnostic_setting" "function" {
  count                      = var.enable_application_insights ? 1 : 0
  name                       = "function-diagnostics"
  target_resource_id         = azurerm_linux_function_app.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "FunctionAppLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}