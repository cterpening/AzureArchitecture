resource "azurerm_managed_redis" "catalog" {
  count                     = var.high_availability_enabled ? 1 : 0
  name                      = "cache-${var.name}"
  location                  = var.location
  resource_group_name       = azurerm_resource_group.main.name
  sku_name                  = "Balanced_B3"
  high_availability_enabled = true
  public_network_access     = "Disabled"
  default_database {
    access_keys_authentication_enabled = false
    client_protocol                    = "Encrypted"
    clustering_policy                  = "EnterpriseCluster"
    eviction_policy                    = "VolatileLRU"
  }
  tags = local.tags
}
resource "azurerm_managed_redis_access_policy_assignment" "web" {
  count            = var.high_availability_enabled ? 1 : 0
  managed_redis_id = azurerm_managed_redis.catalog[0].id
  object_id        = azurerm_user_assigned_identity.app["web"].principal_id
}
resource "azurerm_private_dns_zone" "redis" {
  count               = var.high_availability_enabled ? 1 : 0
  name                = "privatelink.redis.azure.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "redis" {
  count               = var.high_availability_enabled ? 1 : 0
  name                = "workload"
  private_dns_zone_id = azurerm_private_dns_zone.redis[0].id
  virtual_network_id  = azurerm_virtual_network.main.id
  tags                = local.tags
}
resource "azurerm_private_endpoint" "redis" {
  count               = var.high_availability_enabled ? 1 : 0
  name                = "pe-cache-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.main["endpoints"].id
  private_service_connection {
    name                           = "cache"
    private_connection_resource_id = azurerm_managed_redis.catalog[0].id
    subresource_names              = ["redisEnterprise"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "private"
    private_dns_zone_ids = [azurerm_private_dns_zone.redis[0].id]
  }
  tags = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "redis" {
  count                      = var.high_availability_enabled ? 1 : 0
  name                       = "cache-metrics"
  target_resource_id         = azurerm_managed_redis.catalog[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_metric { category = "AllMetrics" }
}
