resource "azurerm_virtual_network" "main" {
  name                = "${var.prefix}-vnet"
  resource_group_name = local.rg
  location            = var.location
  address_space       = ["10.73.0.0/16"]
  tags                = local.tags
}
resource "azurerm_subnet" "integration" {
  name                 = "apps"
  resource_group_name  = local.rg
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.73.1.0/26"]
  delegation {
    name = "apps"
    service_delegation {
      name    = "Microsoft.Web/serverFarms"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}
resource "azurerm_subnet" "endpoints" {
  name                 = "endpoints"
  resource_group_name  = local.rg
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.73.2.0/27"]
}
locals {
  private_services = {
    sql    = { group = "sqlServer", id = azurerm_mssql_server.sql.id, zone = "privatelink.database.windows.net" }
    worker = { group = "sites", id = azurerm_linux_function_app.worker.id, zone = "privatelink.azurewebsites.net" }
    redis  = { group = "redisEnterprise", id = azurerm_managed_redis.cache.id, zone = "privatelink.redis.azure.net" }
  }
}
resource "azurerm_private_dns_zone" "data" {
  for_each            = local.private_services
  name                = each.value.zone
  resource_group_name = local.rg
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "link" {
  for_each              = local.private_services
  name                  = "cache-vnet"
  resource_group_name   = local.rg
  private_dns_zone_name = azurerm_private_dns_zone.data[each.key].name
  virtual_network_id    = azurerm_virtual_network.main.id
  tags                  = local.tags
}
resource "azurerm_private_endpoint" "data" {
  for_each            = local.private_services
  name                = "${var.prefix}-${each.key}-pe"
  resource_group_name = local.rg
  location            = var.location
  subnet_id           = azurerm_subnet.endpoints.id
  tags                = local.tags
  private_service_connection {
    name                           = each.key
    private_connection_resource_id = each.value.id
    is_manual_connection           = false
    subresource_names              = [each.value.group]
  }
  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.data[each.key].id]
  }
}
