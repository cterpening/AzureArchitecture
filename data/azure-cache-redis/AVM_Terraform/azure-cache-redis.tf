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

module "redis_main" {
  source  = "Azure/avm-res-cache-redis/azurerm"
  version = "0.5.0"

  name                = "redis-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  capacity            = var.redis_capacity
  sku_name            = var.redis_sku
  minimum_tls_version = "1.2"
  tags                = local.common_tags
  zones               = var.redis_sku == "Premium" ? ["1", "2"] : null
  enable_non_ssl_port = false
  redis_configuration = {
    maxmemory_reserved            = 50
    maxmemory_delta               = 50
    maxmemory_policy              = "allkeys-lru"
    rdb_backup_enabled            = var.redis_sku == "Premium" ? true : false
    rdb_backup_frequency          = var.redis_sku == "Premium" ? 60 : null
    rdb_backup_max_snapshot_count = var.redis_sku == "Premium" ? 1 : null
    rdb_storage_connection_string = var.redis_sku == "Premium" ? azurerm_storage_account.backup[0].primary_blob_connection_string : null
  }
  public_network_access_enabled = true
  enable_telemetry              = var.enable_avm_telemetry
}

module "redis_secondary" {
  source  = "Azure/avm-res-cache-redis/azurerm"
  version = "0.5.0"

  count               = var.redis_sku == "Premium" && var.enable_geo_replication ? 1 : 0
  name                = "redis-${var.project_name}-${var.environment}-sec-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.secondary_location
  capacity            = var.redis_capacity
  sku_name            = var.redis_sku
  minimum_tls_version = "1.2"
  tags                = merge(local.common_tags, { "Role" : "secondary" })
  enable_non_ssl_port = false
  redis_configuration = {

  }
  public_network_access_enabled = true
  enable_telemetry              = var.enable_avm_telemetry
}

resource "azurerm_redis_linked_server" "geo" {
  count                       = var.redis_sku == "Premium" && var.enable_geo_replication ? 1 : 0
  target_redis_cache_name     = nonsensitive(module.redis_main.resource.name)
  resource_group_name         = azurerm_resource_group.main.name
  linked_redis_cache_id       = module.redis_secondary[0].resource_id
  linked_redis_cache_location = var.secondary_location
  server_role                 = "Secondary"
}

resource "azurerm_storage_account" "backup" {
  count                    = var.redis_sku == "Premium" ? 1 : 0
  name                     = "stredis${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = local.common_tags
}

resource "azurerm_service_plan" "main" {
  name                = "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = "B2"
  tags                = local.common_tags
}

resource "azurerm_linux_web_app" "main" {
  name                = "app-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  service_plan_id     = azurerm_service_plan.main.id
  tags                = local.common_tags

  site_config {
    always_on = true
    application_stack {
      node_version = "24-lts"
    }
  }

  app_settings = {
    REDIS_CONNECTION_STRING               = module.redis_main.resource.primary_connection_string
    APPLICATIONINSIGHTS_CONNECTION_STRING = one(azurerm_application_insights.main[*].connection_string)
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  purge_protection_enabled   = true
  rbac_authorization_enabled = true
  tags                       = local.common_tags
}

resource "azurerm_key_vault_secret" "redis_conn" {
  name         = "redis-connection-string"
  value        = module.redis_main.resource.primary_connection_string
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.deployer_kv]
}

resource "azurerm_role_assignment" "deployer_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "app_kv_reader" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}
