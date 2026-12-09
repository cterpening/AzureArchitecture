# Azure Content Safety Service (optional)
resource "azurerm_cognitive_account" "content_safety" {
  count               = var.enable_content_safety ? 1 : 0
  name                = local.content_safety_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  kind                = "ContentSafety"
  sku_name            = "S0"

  custom_subdomain_name = local.content_safety_name

  identity {
    type = "SystemAssigned"
  }

  network_acls {
    default_action = var.enable_private_endpoints ? "Deny" : "Allow"
    ip_rules       = var.allowed_ip_addresses

    dynamic "virtual_network_rules" {
      for_each = var.enable_private_endpoints ? [azurerm_subnet.openai[0].id] : []
      content {
        subnet_id = virtual_network_rules.value
      }
    }
  }

  public_network_access_enabled = !var.enable_private_endpoints

  tags = local.common_tags
}

# Private Endpoint for Content Safety (if enabled)
resource "azurerm_private_endpoint" "content_safety" {
  count               = var.enable_content_safety && var.enable_private_endpoints ? 1 : 0
  name                = "${local.content_safety_name}-pe"
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints[0].id

  private_service_connection {
    name                           = "${local.content_safety_name}-psc"
    private_connection_resource_id = azurerm_cognitive_account.content_safety[0].id
    is_manual_connection           = false
    subresource_names              = ["account"]
  }

  private_dns_zone_group {
    name                 = "content-safety-dns-zone-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.content_safety[0].id]
  }

  tags = local.common_tags
}

# Private DNS Zone for Content Safety (if enabled)
resource "azurerm_private_dns_zone" "content_safety" {
  count               = var.enable_content_safety && var.enable_private_endpoints ? 1 : 0
  name                = "privatelink.cognitiveservices.azure.com"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# Link Private DNS Zone to VNet
resource "azurerm_private_dns_zone_virtual_network_link" "content_safety" {
  count                 = var.enable_content_safety && var.enable_private_endpoints ? 1 : 0
  name                  = "${local.content_safety_name}-dns-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.content_safety[0].name
  virtual_network_id    = azurerm_virtual_network.main[0].id
  tags                  = local.common_tags
}
