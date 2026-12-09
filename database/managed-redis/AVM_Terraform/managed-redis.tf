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

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = [var.vnet_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "redis" {
  name                 = "snet-redis"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.redis_subnet_cidr]
}

module "redis_main" {
  source  = "Azure/avm-res-cache-redis/azurerm"
  version = "0.5.0"

  name                = "redis-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
  resource_group_name = azurerm_resource_group.main.name
  managed_identities  = { system_assigned = true }
  zones               = []
  redis_configuration = {
    maxmemory_policy = "allkeys-lru"
  }
  sku_name                      = "Premium"
  capacity                      = var.capacity
  redis_version                 = "6"
  minimum_tls_version           = "1.2"
  public_network_access_enabled = false
  enable_telemetry              = false
}

resource "azurerm_private_endpoint" "redis" {
  name                = "pe-redis-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.redis.id

  private_service_connection {
    name                           = "psc-redis"
    private_connection_resource_id = module.redis_main.resource_id
    subresource_names              = ["redisCache"]
    is_manual_connection           = false
  }

  tags = local.common_tags
}
