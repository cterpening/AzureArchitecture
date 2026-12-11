terraform {
  required_version = ">= 1.11"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
  }
}
provider "azurerm" {
  features {}
}
provider "azapi" {
  disable_default_output = true
}
data "azurerm_client_config" "current" {}
data "azurerm_resource_group" "target" { name = var.resource_group_name }

variable "resource_group_name" { type = string }
variable "prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{4,11}$", var.prefix))
    error_message = "Supply 5 to 12 lowercase letters and digits beginning with a letter."
  }
}
variable "api_audience" {
  type        = string
  description = "Client ID of the single-tenant Entra API registration issuing v2 access tokens."
}
variable "location" {
  type    = string
  default = "eastus2"
}
variable "enable_monitoring" {
  type    = bool
  default = true
}
variable "enable_high_availability" {
  type    = bool
  default = true
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  rg   = data.azurerm_resource_group.target.name
  tags = merge({ Workload = "event-driven-cache", Environment = "dev", DataClassification = "Internal", Owner = "platform-team", CostCenter = "unassigned", ManagedBy = "Terraform" }, var.tags)
}
resource "azurerm_managed_redis" "cache" {
  name                      = "${var.prefix}-redis"
  location                  = var.location
  resource_group_name       = local.rg
  sku_name                  = "Balanced_B3"
  high_availability_enabled = var.enable_high_availability
  public_network_access     = "Disabled"
  tags                      = local.tags
  default_database {
    access_keys_authentication_enabled = false
    client_protocol                    = "Encrypted"
    clustering_policy                  = "EnterpriseCluster"
    eviction_policy                    = "VolatileLRU"
  }
}
resource "azurerm_cosmosdb_account" "source" {
  name                          = "${var.prefix}-cosmos"
  resource_group_name           = local.rg
  location                      = var.location
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  local_authentication_enabled  = false
  public_network_access_enabled = false
  consistency_policy { consistency_level = "Strong" }
  geo_location {
    location          = var.location
    failover_priority = 0
  }
  tags = local.tags
}
resource "azurerm_cosmosdb_sql_database" "catalog" {
  name                = "catalog"
  resource_group_name = local.rg
  account_name        = azurerm_cosmosdb_account.source.name
  throughput          = 400
}
resource "azurerm_cosmosdb_sql_container" "containers" {
  for_each              = { items = "/tenantId", leases = "/id", failures = "/tenantId" }
  name                  = each.key
  resource_group_name   = local.rg
  account_name          = azurerm_cosmosdb_account.source.name
  database_name         = azurerm_cosmosdb_sql_database.catalog.name
  partition_key_paths   = [each.value]
  partition_key_version = 2
}

output "web_app_name" { value = azurerm_linux_web_app.api.name }
output "function_app_name" { value = azurerm_linux_function_app.worker.name }
