terraform {
  required_version = ">= 1.11.0"
  backend "azurerm" {}
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "storage_name" { type = string }
variable "workspace_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({
    Environment = "dev", Workload = "reviewed-storage", ManagedBy = "Terraform"
    Owner       = "platform-team", CostCenter = "unassigned", DataClassification = "Internal"
  }, var.tags)
}
resource "azurerm_storage_account" "records" {
  name                            = var.storage_name
  location                        = var.location
  resource_group_name             = var.resource_group_name
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  account_kind                    = "StorageV2"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  public_network_access           = "Disabled"
  identity { type = "SystemAssigned" }
  tags = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "records" {
  name                       = "reviewed-audit"
  target_resource_id         = azurerm_storage_account.records.id
  log_analytics_workspace_id = var.workspace_id
  enabled_metric { category = "Transaction" }
}
output "storage_id" { value = azurerm_storage_account.records.id }
