# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "environment_main" {
  source  = "Azure/avm-res-app-managedenvironment/azurerm"
  version = "0.2.1"

  name                                       = "cae-${var.environment}"
  location                                   = azurerm_resource_group.main.location
  resource_group_name                        = azurerm_resource_group.main.name
  tags                                       = local.tags
  log_analytics_workspace_destination        = var.enable_monitoring ? "log-analytics" : "none"
  log_analytics_workspace_customer_id        = one(azurerm_log_analytics_workspace.main[*].workspace_id)
  log_analytics_workspace_primary_shared_key = one(azurerm_log_analytics_workspace.main[*].primary_shared_key)
  enable_telemetry                           = var.enable_avm_telemetry
}

resource "azurerm_container_app_job" "main" {
  name                         = "job-processor-${var.environment}"
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  container_app_environment_id = module.environment_main.resource_id
  tags                         = local.tags

  replica_timeout_in_seconds = 600
  replica_retry_limit        = 3

  manual_trigger_config {
    parallelism              = 1
    replica_completion_count = 1
  }

  template {
    container {
      name   = "processor"
      image  = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
      cpu    = 0.5
      memory = "1Gi"
    }
  }
}
