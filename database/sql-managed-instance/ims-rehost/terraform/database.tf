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
variable "managed_instance_id" { type = string }
variable "database_name" {
  type = string
  validation {
    condition     = can(regex("^IMSPilot[A-Za-z0-9_]{1,24}$", var.database_name))
    error_message = "Use an IMSPilot-prefixed, disposable database name."
  }
}
resource "azurerm_mssql_managed_database" "pilot" {
  name                = var.database_name
  managed_instance_id = var.managed_instance_id
}
output "database_id" { value = azurerm_mssql_managed_database.pilot.id }
