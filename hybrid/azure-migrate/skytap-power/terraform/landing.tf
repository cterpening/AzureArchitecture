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
variable "storage_account_id" { type = string }
variable "backup_writer_object_id" { type = string }
variable "restore_reader_object_id" { type = string }

resource "azurerm_storage_container" "pilot" {
  name                  = "skytap-power-pilot"
  storage_account_id    = var.storage_account_id
  container_access_type = "private"
}
locals {
  scope = "${var.storage_account_id}/blobServices/default/containers/${azurerm_storage_container.pilot.name}"
}
resource "azurerm_role_assignment" "writer" {
  scope                = local.scope
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.backup_writer_object_id
}
resource "azurerm_role_assignment" "reader" {
  scope                = local.scope
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = var.restore_reader_object_id
  lifecycle {
    precondition {
      condition     = lower(var.restore_reader_object_id) != lower(var.backup_writer_object_id)
      error_message = "Use separate backup and restore identities."
    }
  }
}
output "container_scope" { value = local.scope }
