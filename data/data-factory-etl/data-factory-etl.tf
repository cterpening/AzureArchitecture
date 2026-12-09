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

resource "azurerm_storage_account" "raw" {
  name                            = "straw${var.project_name}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  account_kind                    = "StorageV2"
  is_hns_enabled                  = true # ADLS Gen2
  tags                            = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_account" "curated" {
  name                            = "stcurated${var.project_name}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  account_kind                    = "StorageV2"
  is_hns_enabled                  = true # ADLS Gen2
  tags                            = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_container" "landing" {
  name                  = "landing"
  storage_account_id    = azurerm_storage_account.raw.id
  container_access_type = "private"
}

resource "azurerm_storage_container" "curated" {
  name                  = "curated"
  storage_account_id    = azurerm_storage_account.curated.id
  container_access_type = "private"
}

resource "azurerm_mssql_server" "main" {
  name                         = "sql-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_login
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
  tags                         = local.common_tags

  identity {
    type = "SystemAssigned"
  }

  azuread_administrator {
    login_username = "aad-admin"
    object_id      = data.azurerm_client_config.current.object_id
  }
}

resource "azurerm_mssql_database" "main" {
  name      = "sqldb-${var.project_name}-${var.environment}"
  server_id = azurerm_mssql_server.main.id
  sku_name  = var.sql_sku
  tags      = local.common_tags
}

resource "azurerm_mssql_firewall_rule" "azure_services" {
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  purge_protection_enabled   = true
  soft_delete_retention_days = 90
  rbac_authorization_enabled = true
  tags                       = local.common_tags
}

resource "azurerm_data_factory" "main" {
  name                = "adf-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }

  global_parameter {
    name  = "environment"
    type  = "String"
    value = var.environment
  }
}

resource "azurerm_data_factory_linked_service_key_vault" "main" {
  name            = "ls-keyvault-${local.resource_suffix}"
  data_factory_id = azurerm_data_factory.main.id
  key_vault_id    = azurerm_key_vault.main.id
}

resource "azurerm_data_factory_linked_service_azure_blob_storage" "raw" {
  name                 = "ls-raw-storage-${local.resource_suffix}"
  data_factory_id      = azurerm_data_factory.main.id
  use_managed_identity = true
  service_endpoint     = azurerm_storage_account.raw.primary_blob_endpoint
}

resource "azurerm_data_factory_linked_service_azure_blob_storage" "curated" {
  name                 = "ls-curated-storage-${local.resource_suffix}"
  data_factory_id      = azurerm_data_factory.main.id
  use_managed_identity = true
  service_endpoint     = azurerm_storage_account.curated.primary_blob_endpoint
}

resource "azurerm_role_assignment" "adf_raw_contributor" {
  scope                = azurerm_storage_account.raw.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_data_factory.main.identity[0].principal_id
}

resource "azurerm_role_assignment" "adf_curated_contributor" {
  scope                = azurerm_storage_account.curated.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_data_factory.main.identity[0].principal_id
}

resource "azurerm_role_assignment" "adf_kv_secrets" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_data_factory.main.identity[0].principal_id
}