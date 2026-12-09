###############################################################################
# Managed Identity for Azure AI Search
###############################################################################
resource "azurerm_user_assigned_identity" "search" {
  name                = local.identity_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

###############################################################################
# Azure AI Search Service
###############################################################################
module "search_main" {
  source  = "Azure/avm-res-search-searchservice/azurerm"
  version = "0.4.0"

  name                = local.search_service_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.search_sku
  replica_count       = var.replica_count
  partition_count     = var.partition_count
  semantic_search_sku = var.search_sku == "free" ? null : "free"
  tags                = local.tags
  managed_identities  = { system_assigned = true }
  enable_telemetry    = var.enable_avm_telemetry
}

###############################################################################
# Storage Account for indexer data source (blob documents)
###############################################################################
resource "azurerm_storage_account" "docs" {
  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_container" "documents" {
  name                  = "documents"
  storage_account_name  = azurerm_storage_account.docs.name
  container_access_type = "private"
}

###############################################################################
# RBAC: Search service identity → Storage Blob Data Reader
###############################################################################
resource "azurerm_role_assignment" "search_storage_reader" {
  scope                = azurerm_storage_account.docs.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = nonsensitive(module.search_main.resource.identity[0].principal_id)
}

###############################################################################
# Diagnostic Settings (optional — requires Log Analytics workspace)
###############################################################################
resource "azurerm_monitor_diagnostic_setting" "search" {
  count                      = var.log_analytics_workspace_id != "" ? 1 : 0
  name                       = "diag-${local.search_service_name}"
  target_resource_id         = module.search_main.resource_id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "OperationLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
