resource "azurerm_web_pubsub" "main" {
  count = var.enable_web_pubsub ? 1 : 0

  name                = local.web_pubsub_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.web_pubsub_sku
  capacity            = var.web_pubsub_capacity

  public_network_access_enabled = true
  local_auth_enabled            = false
  aad_auth_enabled              = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_web_pubsub_hub" "game_events" {
  count = var.enable_web_pubsub ? 1 : 0

  name          = "game-events"
  web_pubsub_id = azurerm_web_pubsub.main[0].id

  event_handler {
    url_template       = "https://placeholder.example.com/api/game-events"
    user_event_pattern = "*"
    system_events      = ["connect", "connected", "disconnected"]
  }

  anonymous_connections_enabled = false

  depends_on = [azurerm_web_pubsub.main]
}
