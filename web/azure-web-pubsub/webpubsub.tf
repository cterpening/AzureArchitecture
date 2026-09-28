###############################################################################
# Azure Web PubSub Service
###############################################################################
resource "azurerm_web_pubsub" "main" {
  name                = local.service_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = var.sku
  capacity            = var.capacity

  public_network_access_enabled = true
  tls_client_cert_enabled       = false

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

###############################################################################
# Web PubSub Hub — default hub
###############################################################################
resource "azurerm_web_pubsub_hub" "default" {
  name          = "default"
  web_pubsub_id = azurerm_web_pubsub.main.id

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
  target_resource_id         = azurerm_web_pubsub.main.id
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
