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

module "sql_main" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = "sql-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                              = azurerm_resource_group.main.location
  tags                                  = local.common_tags
  resource_group_name                   = azurerm_resource_group.main.name
  managed_identities                    = { system_assigned = true }
  server_version                        = "12.0"
  generate_administrator_login_password = false
  azuread_administrator = {
    login_username = "aad-admin"
    object_id      = data.azurerm_client_config.current.object_id
  }
  public_network_access_enabled = true
  administrator_login           = var.sql_admin_login
  administrator_login_password  = var.sql_admin_password
  enable_telemetry              = false
}

resource "azurerm_mssql_firewall_rule" "azure_services" {
  name             = "AllowAzureServices"
  server_id        = module.sql_main.resource_id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

resource "azurerm_mssql_elasticpool" "main" {
  name                = "ep-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  server_name         = module.sql_main.resource_name
  license_type        = "LicenseIncluded"
  max_size_gb         = var.pool_max_size_gb
  tags                = local.common_tags

  sku {
    name     = var.pool_sku_name
    tier     = var.pool_sku_tier
    capacity = var.pool_capacity_dtu
    family   = var.pool_sku_family
  }

  per_database_settings {
    min_capacity = var.db_min_dtu
    max_capacity = var.db_max_dtu
  }
}

resource "azurerm_mssql_database" "tenant_a" {
  name            = "sqldb-${var.project_name}-tenant-a"
  server_id       = module.sql_main.resource_id
  elastic_pool_id = azurerm_mssql_elasticpool.main.id
  sku_name        = "ElasticPool"
  tags            = merge(local.common_tags, { Tenant = "A" })
}

resource "azurerm_mssql_database" "tenant_b" {
  name            = "sqldb-${var.project_name}-tenant-b"
  server_id       = module.sql_main.resource_id
  elastic_pool_id = azurerm_mssql_elasticpool.main.id
  sku_name        = "ElasticPool"
  tags            = merge(local.common_tags, { Tenant = "B" })
}

resource "azurerm_mssql_database" "tenant_c" {
  name            = "sqldb-${var.project_name}-tenant-c"
  server_id       = module.sql_main.resource_id
  elastic_pool_id = azurerm_mssql_elasticpool.main.id
  sku_name        = "ElasticPool"
  tags            = merge(local.common_tags, { Tenant = "C" })
}
