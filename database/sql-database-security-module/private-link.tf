resource "azurerm_private_dns_zone" "sql" {
  count               = var.enable_private_endpoint && var.vnet_id != null ? 1 : 0
  name                = var.private_dns_zone_name
  resource_group_name = var.resource_group_name
  tags                = local.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "sql" {
  count                 = length(azurerm_private_dns_zone.sql)
  name                  = "link-${var.environment}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.sql[0].name
  virtual_network_id    = var.vnet_id
  registration_enabled  = false
}

resource "azurerm_private_endpoint" "sql" {
  count               = var.enable_private_endpoint && var.private_endpoint_subnet_id != null ? 1 : 0
  name                = "pe-${var.sql_server_name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.private_endpoint_subnet_id
  tags                = local.tags

  private_service_connection {
    name                           = "sql-connection"
    private_connection_resource_id = azurerm_mssql_server.main.id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }
  dynamic "private_dns_zone_group" {
    for_each = azurerm_private_dns_zone.sql
    content {
      name                 = "default"
      private_dns_zone_ids = [private_dns_zone_group.value.id]
    }
  }
}
