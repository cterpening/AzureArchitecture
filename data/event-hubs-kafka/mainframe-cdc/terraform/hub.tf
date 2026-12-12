terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 5.16" }
  }
}
provider "azurerm" {
  features {}
  resource_provider_registrations = "none"
}
variable "namespace_id" { type = string }
variable "hub_name" {
  type = string
  validation {
    condition     = contains(["qlik-pilot", "precisely-pilot"], var.hub_name)
    error_message = "Select a dedicated vendor pilot event hub."
  }
}
variable "sender_object_id" { type = string }
variable "receiver_object_id" { type = string }
resource "azurerm_eventhub" "changes" {
  name            = var.hub_name
  namespace_id    = var.namespace_id
  partition_count = 1
  retention_description {
    cleanup_policy          = "Delete"
    retention_time_in_hours = 168
  }
}
resource "azurerm_role_assignment" "send" {
  scope                = azurerm_eventhub.changes.id
  role_definition_name = "Azure Event Hubs Data Sender"
  principal_id         = var.sender_object_id
}
resource "azurerm_role_assignment" "receive" {
  scope                = azurerm_eventhub.changes.id
  role_definition_name = "Azure Event Hubs Data Receiver"
  principal_id         = var.receiver_object_id
}
output "topic" { value = azurerm_eventhub.changes.name }
