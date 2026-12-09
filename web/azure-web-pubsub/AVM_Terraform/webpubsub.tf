###############################################################################
# Azure Web PubSub Service
###############################################################################
module "webpubsub_main" {
  source  = "Azure/avm-res-signalrservice-webpubsub/azure"
  version = "0.2.0"

  name                          = local.service_name
  location                      = azurerm_resource_group.main.location
  tags                          = local.tags
  parent_id                     = azurerm_resource_group.main.id
  managed_identities            = { system_assigned = true }
  sku                           = { name = var.sku, capacity = var.capacity }
  client_certificate_enabled    = false
  local_auth_enabled            = true
  public_network_access_enabled = true
  enable_telemetry              = false
}

data "azurerm_web_pubsub" "main_export" {
  name                = module.webpubsub_main.name
  resource_group_name = azurerm_resource_group.main.name
}

###############################################################################
# Web PubSub Hub — default hub
###############################################################################
resource "azurerm_web_pubsub_hub" "default" {
  name          = "default"
  web_pubsub_id = module.webpubsub_main.resource_id

  event_handler {
    url_template       = "https://placeholder.azurewebsites.net/api/webpubsub"
    user_event_pattern = "*"
    system_events      = ["connect", "connected", "disconnected"]
  }

  anonymous_connections_enabled = false
}

###############################################################################
# Diagnostic Settings (optional)
###############################################################################
resource "azurerm_monitor_diagnostic_setting" "webpubsub" {
  count                      = var.log_analytics_workspace_id != "" ? 1 : 0
  name                       = "diag-${local.service_name}"
  target_resource_id         = module.webpubsub_main.resource_id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "ConnectivityLogs"
  }

  enabled_log {
    category = "MessagingLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
