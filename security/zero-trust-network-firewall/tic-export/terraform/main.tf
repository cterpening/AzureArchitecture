terraform {
  required_version = ">= 1.11"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}
provider "azurerm" {
  features {}
}

variable "firewall_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.Network/azureFirewalls/[^/]+$", var.firewall_id))
    error_message = "Provide the pilot Azure Firewall resource ID."
  }
}
variable "namespace_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.EventHub/namespaces/[^/]+$", var.namespace_id))
    error_message = "Provide the destination Event Hubs namespace ID."
  }
}
variable "diagnostics_rule_name" { type = string }
variable "location" { type = string }
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "environment" { type = string }

resource "azurerm_user_assigned_identity" "witness" {
  name                = "tic-firewall-witness"
  resource_group_name = split("/", var.namespace_id)[4]
  location            = var.location
  tags = {
    Environment        = var.environment
    Workload           = "tic-firewall-pilot"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Restricted"
  }
}

resource "azurerm_eventhub" "pilot" {
  name              = "tic-firewall-pilot"
  namespace_id      = var.namespace_id
  partition_count   = 2
  message_retention = 2
}
resource "azurerm_eventhub_consumer_group" "witness" {
  name                = "agency-witness"
  namespace_name      = split("/", var.namespace_id)[8]
  resource_group_name = split("/", var.namespace_id)[4]
  eventhub_name       = azurerm_eventhub.pilot.name
}
resource "azurerm_role_assignment" "receiver" {
  scope                = azurerm_eventhub.pilot.id
  role_definition_name = "Azure Event Hubs Data Receiver"
  principal_id         = azurerm_user_assigned_identity.witness.principal_id
}
resource "azurerm_monitor_diagnostic_setting" "export" {
  name                           = "tic-firewall-export"
  target_resource_id             = var.firewall_id
  eventhub_name                  = azurerm_eventhub.pilot.name
  eventhub_authorization_rule_id = "${var.namespace_id}/authorizationRules/${var.diagnostics_rule_name}"
  enabled_log { category = "AzureFirewallNetworkRule" }
}
output "hub_name" { value = azurerm_eventhub.pilot.name }
output "consumer_group" { value = azurerm_eventhub_consumer_group.witness.name }
output "receiver_client_id" { value = azurerm_user_assigned_identity.witness.client_id }
