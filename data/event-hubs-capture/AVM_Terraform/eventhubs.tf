resource "azurerm_storage_account" "adls" {
  name                     = local.adls_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = true
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_data_lake_gen2_filesystem" "capture" {
  name               = "capture"
  storage_account_id = azurerm_storage_account.adls.id
}

module "namespace_main" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = local.namespace_name
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  sku                           = "Standard"
  capacity                      = 2
  tags                          = local.tags
  local_authentication_enabled  = true
  public_network_access_enabled = true
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_eventhub" "main" {
  name                = local.eventhub_name
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 4
  message_retention   = 7

  capture_description {
    enabled             = true
    encoding            = "Avro"
    interval_in_seconds = var.capture_interval_seconds
    size_limit_in_bytes = var.capture_size_limit_bytes

    destination {
      name                = "EventHubArchive.AzureBlockBlob"
      archive_name_format = "{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}"
      blob_container_name = azurerm_storage_data_lake_gen2_filesystem.capture.name
      storage_account_id  = azurerm_storage_account.adls.id
    }
  }
}

resource "azurerm_monitor_diagnostic_setting" "eh" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-${local.namespace_name}"
  target_resource_id         = module.namespace_main.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ArchiveLogs"
  }
  enabled_log {
    category = "OperationalLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
