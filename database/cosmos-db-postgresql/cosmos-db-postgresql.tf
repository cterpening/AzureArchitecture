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

resource "azurerm_cosmosdb_postgresql_cluster" "main" {
  name                            = "citus-${var.project_name}-${local.environment}-${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  administrator_login_password    = var.admin_password
  coordinator_storage_quota_in_mb = var.coordinator_storage_mb
  coordinator_vcore_count         = var.coordinator_vcores
  node_count                      = var.node_count
  node_storage_quota_in_mb        = var.node_storage_mb
  node_vcores                     = var.node_vcores
  ha_enabled                      = var.ha_enabled
  preferred_primary_zone          = "1"
  shards_on_coordinator_enabled   = false
  tags                            = local.common_tags
}

resource "azurerm_cosmosdb_postgresql_firewall_rule" "azure_services" {
  name             = "AllowAzureServices"
  cluster_id       = azurerm_cosmosdb_postgresql_cluster.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}