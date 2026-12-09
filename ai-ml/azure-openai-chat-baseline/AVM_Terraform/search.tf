# Azure Cognitive Search Service
module "search_main" {
  source  = "Azure/avm-res-search-searchservice/azurerm"
  version = "0.4.0"

  name                          = local.search_name
  resource_group_name           = azurerm_resource_group.main.name
  location                      = local.location
  sku                           = var.search_sku
  local_authentication_enabled  = true
  authentication_failure_mode   = "http401WithBearerChallenge"
  semantic_search_sku           = var.enable_semantic_search ? "standard" : null
  replica_count                 = var.search_replica_count
  partition_count               = var.search_partition_count
  public_network_access_enabled = !var.enable_private_endpoints
  tags                          = local.common_tags
  managed_identities            = { system_assigned = true }
  enable_telemetry              = var.enable_avm_telemetry
}

# Private Endpoint for Search Service (if enabled)
resource "azurerm_private_endpoint" "search" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.search_name}-pe"
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints[0].id

  private_service_connection {
    name                           = "${local.search_name}-psc"
    private_connection_resource_id = module.search_main.resource_id
    is_manual_connection           = false
    subresource_names              = ["searchService"]
  }

  private_dns_zone_group {
    name                 = "search-dns-zone-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.search[0].id]
  }

  tags = local.common_tags
}

# Private DNS Zone for Search Service (if enabled)
resource "azurerm_private_dns_zone" "search" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "privatelink.search.windows.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# Link Private DNS Zone to VNet
resource "azurerm_private_dns_zone_virtual_network_link" "search" {
  count                 = var.enable_private_endpoints ? 1 : 0
  name                  = "${local.search_name}-dns-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.search[0].name
  virtual_network_id    = azurerm_virtual_network.main[0].id
  tags                  = local.common_tags
}
