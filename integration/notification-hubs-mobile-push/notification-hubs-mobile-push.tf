# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_notification_hub_namespace" "main" {
  name                = "nhns-${var.project_name}-${local.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  namespace_type      = "NotificationHub"
  sku_name            = var.sku_name
  tags                = local.common_tags
}

resource "azurerm_notification_hub" "main" {
  name                = "nh-${var.project_name}-${local.environment}"
  namespace_name      = azurerm_notification_hub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  # Apple Push Notification Service (APNS) — sandbox token-based auth
  dynamic "apns_credential" {
    for_each = var.apns_key_id != "" ? [1] : []
    content {
      application_mode = var.apns_application_mode
      bundle_id        = var.apns_bundle_id
      key_id           = var.apns_key_id
      team_id          = var.apns_team_id
      token            = var.apns_token
    }
  }

  # Google Cloud Messaging / Firebase (FCM v1)
  dynamic "gcm_credential" {
    for_each = var.gcm_api_key != "" ? [1] : []
    content {
      api_key = var.gcm_api_key
    }
  }
}

resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${local.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_servicebus_queue" "push_results" {
  name         = "push-results"
  namespace_id = azurerm_servicebus_namespace.main.id

  max_delivery_count                   = 5
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P7D"
}