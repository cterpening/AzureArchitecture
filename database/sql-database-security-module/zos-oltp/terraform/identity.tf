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
variable "name" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "issuer" {
  type = string
  validation {
    condition     = can(regex("^https://[^ /]+/[^ ]+$", var.issuer))
    error_message = "Expected an HTTPS AKS issuer."
  }
}
resource "azurerm_user_assigned_identity" "terminal" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
}
resource "azurerm_federated_identity_credential" "terminal" {
  name                      = "terminal"
  user_assigned_identity_id = azurerm_user_assigned_identity.terminal.id
  issuer                    = var.issuer
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = "system:serviceaccount:zos-pilot:terminal"
}
output "client_id" { value = azurerm_user_assigned_identity.terminal.client_id }
output "principal_id" { value = azurerm_user_assigned_identity.terminal.principal_id }
