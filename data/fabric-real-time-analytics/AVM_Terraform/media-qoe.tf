variable "media_qoe" {
  description = "Enable the media consumer group and grant its workspace receiver and trusted producer access to this hub."
  type = object({
    workspace_identity_id = string
    producer_identity_id  = string
  })
  default = null
}

resource "azurerm_eventhub_consumer_group" "media" {
  count               = var.media_qoe == null ? 0 : 1
  name                = "media-qoe"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  eventhub_name       = azurerm_eventhub.main.name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_role_assignment" "media_receiver" {
  count                = var.media_qoe == null ? 0 : 1
  scope                = azurerm_eventhub.main.id
  role_definition_name = "Azure Event Hubs Data Receiver"
  principal_id         = var.media_qoe.workspace_identity_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "media_sender" {
  count                = var.media_qoe == null ? 0 : 1
  scope                = azurerm_eventhub.main.id
  role_definition_name = "Azure Event Hubs Data Sender"
  principal_id         = var.media_qoe.producer_identity_id
  principal_type       = "ServicePrincipal"
}
