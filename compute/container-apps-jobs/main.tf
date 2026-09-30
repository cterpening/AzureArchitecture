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
  features {}
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Container Apps Environment
# ---------------------------------------------------------------------------

resource "azurerm_container_app_environment" "main" {
  name                       = "cae-${var.project_name}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  tags                       = local.common_tags
}

# ---------------------------------------------------------------------------
# Storage Account (job input/output blobs)
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_container" "jobs" {
  name                  = "job-outputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

# ---------------------------------------------------------------------------
# Container App — Scheduled Job (cron trigger)
# ---------------------------------------------------------------------------

resource "azurerm_container_app_job" "scheduled" {
  name                         = "caj-sched-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  container_app_environment_id = azurerm_container_app_environment.main.id
  replica_timeout_in_seconds   = var.job_timeout_seconds
  replica_retry_limit          = var.job_retry_limit
  tags                         = local.common_tags

  schedule_trigger_config {
    cron_expression          = var.cron_expression
    parallelism              = 1
    replica_completion_count = 1
  }

  template {
    container {
      name   = "job-worker"
      image  = var.job_image
      cpu    = var.job_cpu
      memory = var.job_memory

      env {
        name  = "AZURE_STORAGE_ACCOUNT"
        value = azurerm_storage_account.main.name
      }

      env {
        name  = "OUTPUT_CONTAINER"
        value = azurerm_storage_container.jobs.name
      }
    }
  }

  identity {
    type = "SystemAssigned"
  }
}

# ---------------------------------------------------------------------------
# Container App — Event-Driven Job (queue trigger via KEDA)
# ---------------------------------------------------------------------------

resource "azurerm_storage_queue" "trigger" {
  name                 = "job-trigger-queue"
  storage_account_name = azurerm_storage_account.main.name
}

resource "azurerm_container_app_job" "event_driven" {
  name                         = "caj-evnt-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  container_app_environment_id = azurerm_container_app_environment.main.id
  replica_timeout_in_seconds   = var.job_timeout_seconds
  replica_retry_limit          = var.job_retry_limit
  tags                         = local.common_tags

  event_trigger_config {
    replica_completion_count = 1
    parallelism              = var.event_job_parallelism

    scale {
      min_executions              = 0
      max_executions              = var.event_job_max_executions
      polling_interval_in_seconds = 30

      rules {
        name             = "queue-scale-rule"
        custom_rule_type = "azure-queue"
        metadata = {
          accountName       = azurerm_storage_account.main.name
          queueName         = azurerm_storage_queue.trigger.name
          queueLength       = "5"
          connectionFromEnv = "AZURE_STORAGE_CONNECTION_STRING"
        }
      }
    }
  }

  template {
    container {
      name   = "event-worker"
      image  = var.job_image
      cpu    = var.job_cpu
      memory = var.job_memory

      env {
        name  = "AZURE_STORAGE_ACCOUNT"
        value = azurerm_storage_account.main.name
      }
    }
  }

  identity {
    type = "SystemAssigned"
  }
}

# ---------------------------------------------------------------------------
# RBAC — Job identities as Storage Blob Data Contributor
# ---------------------------------------------------------------------------

resource "azurerm_role_assignment" "scheduled_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_container_app_job.scheduled.identity[0].principal_id
}

resource "azurerm_role_assignment" "event_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_container_app_job.event_driven.identity[0].principal_id
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 14 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "job_image" {
  description = "Container image for job workers (e.g. mcr.microsoft.com/azure-cli:latest)"
  type        = string
  default     = "mcr.microsoft.com/azure-cli:latest"
}

variable "job_cpu" {
  description = "CPU allocation for job containers (e.g. 0.25, 0.5, 1.0)"
  type        = number
  default     = 0.5
}

variable "job_memory" {
  description = "Memory allocation for job containers (e.g. '1Gi', '0.5Gi')"
  type        = string
  default     = "1Gi"
}

variable "job_timeout_seconds" {
  description = "Max seconds a job replica can run before being terminated"
  type        = number
  default     = 1800
}

variable "job_retry_limit" {
  description = "Number of retries on job failure"
  type        = number
  default     = 2
}

variable "cron_expression" {
  description = "Cron expression for scheduled job (e.g. '0 */6 * * *' = every 6 hours)"
  type        = string
  default     = "0 */6 * * *"
}

variable "event_job_parallelism" {
  description = "Number of parallel replicas per event-driven job execution"
  type        = number
  default     = 1
}

variable "event_job_max_executions" {
  description = "Maximum concurrent event-driven job executions"
  type        = number
  default     = 10
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "container_app_environment_id" {
  value = azurerm_container_app_environment.main.id
}

output "scheduled_job_name" {
  value = azurerm_container_app_job.scheduled.name
}

output "event_driven_job_name" {
  value = azurerm_container_app_job.event_driven.name
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "trigger_queue_name" {
  value = azurerm_storage_queue.trigger.name
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-container-apps-jobs"
  target_resource_id         = azurerm_container_app_job.scheduled.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

