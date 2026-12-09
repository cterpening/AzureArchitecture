# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

module "environment_main" {
  source  = "Azure/avm-res-app-managedenvironment/azurerm"
  version = "0.2.1"

  name                                       = "cae-${var.project_name}-${local.resource_suffix}"
  resource_group_name                        = azurerm_resource_group.main.name
  location                                   = azurerm_resource_group.main.location
  tags                                       = local.common_tags
  log_analytics_workspace_destination        = var.enable_monitoring ? "log-analytics" : "none"
  log_analytics_workspace_customer_id        = one(azurerm_log_analytics_workspace.main[*].workspace_id)
  log_analytics_workspace_primary_shared_key = one(azurerm_log_analytics_workspace.main[*].primary_shared_key)
  enable_telemetry                           = var.enable_avm_telemetry
}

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

resource "azurerm_container_app_job" "scheduled" {
  name                         = "caj-sched-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  container_app_environment_id = module.environment_main.resource_id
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

resource "azurerm_storage_queue" "trigger" {
  name                 = "job-trigger-queue"
  storage_account_name = azurerm_storage_account.main.name
}

resource "azurerm_container_app_job" "event_driven" {
  name                         = "caj-evnt-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  container_app_environment_id = module.environment_main.resource_id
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
