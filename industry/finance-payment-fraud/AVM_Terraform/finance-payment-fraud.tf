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

module "eventhub_main" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = "evhns-${var.project_name}-${local.resource_suffix}"
  tags                          = local.common_tags
  enable_telemetry              = var.enable_avm_telemetry
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  sku                           = "Standard"
  capacity                      = 2
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
}

resource "azurerm_eventhub" "transactions" {
  name                = "payment-transactions"
  namespace_name      = nonsensitive(module.eventhub_main.resource.name)
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 8
  message_retention   = 1
}

resource "azurerm_storage_account" "main" {
  name                            = "st${var.project_name}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_storage_container" "fraud_alerts" {
  name                  = "fraud-alerts"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.project_name}-${local.resource_suffix}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  sku_name                   = "standard"
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  purge_protection_enabled   = true
  soft_delete_retention_days = 90
  enable_rbac_authorization  = true

  tags = local.common_tags
}

resource "azurerm_stream_analytics_job" "main" {
  name                       = "asa-${var.project_name}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  compatibility_level        = "1.2"
  streaming_units            = var.streaming_units
  events_out_of_order_policy = "Adjust"
  output_error_policy        = "Drop"

  identity {
    type = "SystemAssigned"
  }

  transformation_query = <<-EOT
    -- Fraud detection: velocity check for high-frequency transactions
    -- Flags accounts with more than 5 transactions in a 5-minute tumbling window
    SELECT
        AccountId,
        COUNT(*) AS TransactionCount,
        SUM(Amount) AS TotalAmount,
        AVG(Amount) AS AvgAmount,
        MIN(TransactionTime) AS WindowStart,
        MAX(TransactionTime) AS WindowEnd,
        'HIGH_VELOCITY' AS FraudIndicator,
        System.Timestamp() AS DetectedAt
    INTO
        [fraud-output]
    FROM
        [payment-input] TIMESTAMP BY TransactionTime
    GROUP BY
        AccountId,
        TumblingWindow(minute, 5)
    HAVING
        COUNT(*) > 5
        OR SUM(Amount) > 10000
  EOT

  tags = local.common_tags
}
