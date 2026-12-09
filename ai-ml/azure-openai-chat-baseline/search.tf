# Azure Cognitive Search Service
resource "azurerm_search_service" "main" {
  name                = local.search_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  sku                 = var.search_sku

  # The sample queries with managed identity. Existing key-based callers may coexist.
  local_authentication_enabled = true
  authentication_failure_mode  = "http401WithBearerChallenge"

  # Enable semantic search for better relevance
  semantic_search_sku = var.enable_semantic_search ? "standard" : null

  # Replica and partition configuration
  replica_count   = var.search_replica_count
  partition_count = var.search_partition_count

  # Network configuration
  public_network_access_enabled = !var.enable_private_endpoints

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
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
    private_connection_resource_id = azurerm_search_service.main.id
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
