locals {
  access_baseline        = try(var.private_network.baseline, null)
  restrict_public_access = try(var.private_network.restrict_public_access, false)
  private_endpoints = var.private_network == null ? {} : {
    file = {
      target_id = azurerm_storage_account.main.id
      group     = "file"
      zone_id   = var.private_network.file_zone_id
    }
    sync = {
      target_id = azurerm_storage_sync.main.id
      group     = "Afs"
      zone_id   = var.private_network.sync_zone_id
    }
  }
}

resource "azurerm_private_endpoint" "main" {
  for_each            = local.private_endpoints
  name                = "pe-filesync-${var.environment}-${each.key}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = var.private_network.subnet_id
  tags                = local.tags

  private_service_connection {
    name                           = each.key
    private_connection_resource_id = each.value.target_id
    subresource_names              = [each.value.group]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [each.value.zone_id]
  }
}
