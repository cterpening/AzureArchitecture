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
variable "media_share_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.Storage/storageAccounts/[a-z0-9]+/fileServices/default/shares/[a-z0-9-]+$", var.media_share_id))
    error_message = "Supply the existing Azure Files media share ARM ID."
  }
}
variable "reader_group_id" {
  type = string
}
resource "azurerm_role_assignment" "media_reader" {
  scope                = var.media_share_id
  role_definition_name = "Storage File Data SMB Share Reader"
  principal_id         = var.reader_group_id
  principal_type       = "Group"
}
output "media_share_id" { value = var.media_share_id }
