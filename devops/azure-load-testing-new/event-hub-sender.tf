variable "event_hub_target" {
  description = "Existing Event Hub that the load test engine may publish device events to. Leave null to omit sender access."
  type = object({
    subscription_id = string
    resource_group  = string
    namespace       = string
    name            = string
  })
  default = null
  validation {
    condition = var.event_hub_target == null ? true : (
      can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", var.event_hub_target.subscription_id)) &&
      can(regex("^[^/]+$", var.event_hub_target.resource_group)) &&
      can(regex("^[A-Za-z][A-Za-z0-9-]{4,48}[A-Za-z0-9]$", var.event_hub_target.namespace)) &&
      can(regex("^[A-Za-z0-9][A-Za-z0-9._-]{0,255}$", var.event_hub_target.name))
    )
    error_message = "Specify a valid subscription, resource group, namespace and Event Hub entity name."
  }
}

resource "azurerm_role_assignment" "event_hub_sender" {
  count                            = var.event_hub_target == null ? 0 : 1
  scope                            = "/subscriptions/${var.event_hub_target.subscription_id}/resourceGroups/${var.event_hub_target.resource_group}/providers/Microsoft.EventHub/namespaces/${var.event_hub_target.namespace}/eventhubs/${var.event_hub_target.name}"
  role_definition_name             = "Azure Event Hubs Data Sender"
  principal_id                     = azurerm_load_test.main.identity[0].principal_id
  skip_service_principal_aad_check = true
}

output "event_hub_environment" {
  value = var.event_hub_target == null ? null : {
    EVENTHUB_NAMESPACE = var.event_hub_target.namespace
    EVENTHUB_NAME      = var.event_hub_target.name
  }
}
