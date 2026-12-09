module "pubsub_main" {
  source  = "Azure/avm-res-signalrservice-webpubsub/azure"
  version = "0.2.0"
  count   = var.enable_web_pubsub ? 1 : 0

  name                          = local.web_pubsub_name
  tags                          = local.tags
  enable_telemetry              = var.enable_avm_telemetry
  parent_id                     = azurerm_resource_group.main.id
  location                      = azurerm_resource_group.main.location
  sku                           = { name = var.web_pubsub_sku, capacity = var.web_pubsub_capacity }
  managed_identities            = { system_assigned = true }
  aad_auth_enabled              = true
  local_auth_enabled            = false
  public_network_access_enabled = true
}

resource "azurerm_web_pubsub_hub" "game_events" {
  count = var.enable_web_pubsub ? 1 : 0

  name          = "gameevents"
  web_pubsub_id = module.pubsub_main[0].resource_id

  event_handler {
    url_template       = "https://placeholder.example.com/api/game-events"
    user_event_pattern = "*"
    system_events      = ["connect", "connected", "disconnected"]
  }

  anonymous_connections_enabled = false

  depends_on = [module.pubsub_main]
}
