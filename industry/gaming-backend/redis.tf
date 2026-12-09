resource "azurerm_redis_cache" "main" {
  name                = local.redis_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  capacity            = var.redis_capacity
  family              = var.redis_family
  sku_name            = var.redis_sku_name

  non_ssl_port_enabled          = false
  minimum_tls_version           = "1.2"
  public_network_access_enabled = true

  access_keys_authentication_enabled = true

  redis_configuration {
    maxmemory_reserved     = 50
    maxmemory_delta        = 50
    maxmemory_policy       = "allkeys-lru"
    notify_keyspace_events = ""
  }

  patch_schedule {
    day_of_week    = "Sunday"
    start_hour_utc = 2
  }

  tags = local.tags
}
