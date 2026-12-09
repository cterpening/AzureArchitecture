# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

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

resource "azurerm_servicebus_namespace" "main" {
  name                         = "sb-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  sku                          = "Premium"
  capacity                     = 1
  premium_messaging_partitions = 1
  minimum_tls_version          = "1.2"
  local_auth_enabled           = false

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_servicebus_queue" "orders" {
  name                                 = "orders"
  namespace_id                         = azurerm_servicebus_namespace.main.id
  requires_session                     = true
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P7D"
  max_size_in_megabytes                = 1024
  partitioning_enabled                 = false
  lock_duration                        = "PT5M"
}

resource "azurerm_servicebus_queue" "notifications" {
  name                                 = "notifications"
  namespace_id                         = azurerm_servicebus_namespace.main.id
  requires_session                     = false
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P1D"
  max_size_in_megabytes                = 1024
}

resource "azurerm_servicebus_topic" "events" {
  name                  = "events"
  namespace_id          = azurerm_servicebus_namespace.main.id
  default_message_ttl   = "P7D"
  max_size_in_megabytes = 1024
}

resource "azurerm_servicebus_subscription" "analytics_sub" {
  name                                 = "analytics-sub"
  topic_id                             = azurerm_servicebus_topic.events.id
  max_delivery_count                   = 10
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P1D"
}