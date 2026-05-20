resource "azurerm_redis_cache" "main" {
  name                = local.redis_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  capacity            = var.redis_capacity
  family              = var.redis_family
  sku_name            = var.redis_sku_name

  enable_non_ssl_port           = false
  minimum_tls_version           = "1.2"
  public_network_access_enabled = true

  redis_configuration {
    enable_authentication         = true
    maxmemory_reserved            = 50
    maxmemory_delta               = 50
    maxmemory_policy              = "allkeys-lru"
    notify_keyspace_events        = ""
  }

  patch_schedule {
    day_of_week    = "Sunday"
    start_hour_utc = 2
  }

  tags = local.tags
}
