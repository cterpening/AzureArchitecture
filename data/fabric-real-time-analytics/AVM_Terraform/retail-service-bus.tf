variable "retail_service_bus" {
  description = "Optional dedicated Standard namespace and the sender's Entra object ID for Fabric retail analytics."
  type        = object({ namespace_name = string, producer_id = string })
  default     = null
}

resource "azurerm_servicebus_namespace" "retail" {
  count               = var.retail_service_bus == null ? 0 : 1
  name                = var.retail_service_bus.namespace_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  minimum_tls_version = "1.2"
  local_auth_enabled  = true
  tags                = local.tags
}

resource "azurerm_servicebus_topic" "retail" {
  count        = var.retail_service_bus == null ? 0 : 1
  name         = "retail-events"
  namespace_id = azurerm_servicebus_namespace.retail[0].id
}

resource "azurerm_servicebus_subscription" "retail" {
  count                                = var.retail_service_bus == null ? 0 : 1
  name                                 = "fabric-inventory"
  topic_id                             = azurerm_servicebus_topic.retail[0].id
  max_delivery_count                   = 10
  lock_duration                        = "PT1M"
  dead_lettering_on_message_expiration = true
}

resource "azurerm_servicebus_namespace_authorization_rule" "fabric_listen" {
  count        = var.retail_service_bus == null ? 0 : 1
  name         = "fabric-listen"
  namespace_id = azurerm_servicebus_namespace.retail[0].id
  listen       = true
  send         = false
  manage       = false
}

resource "azurerm_role_assignment" "retail_sender" {
  count                = var.retail_service_bus == null ? 0 : 1
  scope                = azurerm_servicebus_topic.retail[0].id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = var.retail_service_bus.producer_id
  principal_type       = "ServicePrincipal"
}
