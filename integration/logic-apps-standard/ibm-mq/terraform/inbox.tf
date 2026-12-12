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
variable "resource_group" { type = string }
variable "site_name" { type = string }
variable "storage_name" { type = string }
variable "vault_name" { type = string }
variable "password_secret_name" { type = string }
data "azurerm_logic_app_standard" "site" {
  name                = var.site_name
  resource_group_name = var.resource_group
}
data "azurerm_storage_account" "account" {
  name                = var.storage_name
  resource_group_name = var.resource_group
}
data "azurerm_key_vault" "vault" {
  name                = var.vault_name
  resource_group_name = var.resource_group
}
resource "azurerm_storage_container" "receipts" {
  name                  = "ibm-mq-receipts"
  container_access_type = "private"
  storage_account_id    = data.azurerm_storage_account.account.id
}
resource "azurerm_role_assignment" "inbox" {
  scope                = "${data.azurerm_storage_account.account.id}/blobServices/default/containers/${azurerm_storage_container.receipts.name}"
  principal_id         = data.azurerm_logic_app_standard.site.identity[0].principal_id
  principal_type       = "ServicePrincipal"
  role_definition_name = "Storage Blob Data Contributor"
}
resource "azurerm_storage_queue" "ready" {
  name               = "ibm-mq-ready"
  storage_account_id = data.azurerm_storage_account.account.id
}
resource "azurerm_role_assignment" "sender" {
  scope                = "${data.azurerm_storage_account.account.id}/queueServices/default/queues/${azurerm_storage_queue.ready.name}"
  principal_id         = data.azurerm_logic_app_standard.site.identity[0].principal_id
  principal_type       = "ServicePrincipal"
  role_definition_name = "Storage Queue Data Message Sender"
}
output "queue_url" { value = "${data.azurerm_storage_account.account.primary_queue_endpoint}${azurerm_storage_queue.ready.name}" }
resource "azurerm_role_assignment" "password" {
  scope                = "${data.azurerm_key_vault.vault.id}/secrets/${var.password_secret_name}"
  principal_id         = data.azurerm_logic_app_standard.site.identity[0].principal_id
  principal_type       = "ServicePrincipal"
  role_definition_name = "Key Vault Secrets User"
}
output "site_id" { value = data.azurerm_logic_app_standard.site.id }
output "inbox_url" { value = "${data.azurerm_storage_account.account.primary_blob_endpoint}${azurerm_storage_container.receipts.name}" }
output "password_reference" { value = "@Microsoft.KeyVault(SecretUri=${data.azurerm_key_vault.vault.vault_uri}secrets/${var.password_secret_name})" }
