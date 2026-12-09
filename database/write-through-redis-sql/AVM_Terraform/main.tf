terraform {
  required_version = ">= 1.12, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "= 0.14.2"
    }
    modtm = {
      source  = "Azure/modtm"
      version = "= 0.3.5"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
  }
}
provider "azurerm" {
  features {}
}
provider "azapi" {}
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
  tags = merge({ Workload = "sql-write-through", Environment = "dev", DataClassification = "Internal", Owner = "platform-team", CostCenter = "unassigned", ManagedBy = "Terraform" }, var.tags)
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

variable "sql_admin_group_name" { type = string }
variable "sql_admin_group_id" {
  type = string
  validation {
    condition     = can(regex("^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$", var.sql_admin_group_id))
    error_message = "Supply the existing Entra SQL administrator group's object ID."
  }
}
module "sql_sql" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = "${var.prefix}-sql"
  location                              = var.location
  tags                                  = local.tags
  resource_group_name                   = local.rg
  server_version                        = "12.0"
  generate_administrator_login_password = false
  azuread_administrator = {
    login_username              = var.sql_admin_group_name
    object_id                   = var.sql_admin_group_id
    tenant_id                   = data.azurerm_client_config.current.tenant_id
    azuread_authentication_only = true
  }
  public_network_access_enabled = false
  connection_policy             = "Proxy"
  enable_telemetry              = false
}
resource "azurerm_mssql_database" "catalog" {
  name                 = "catalog"
  server_id            = module.sql_sql.resource_id
  sku_name             = "S0"
  storage_account_type = "Local"
  tags                 = local.tags
}
output "service_names" {
  value = { api = azurerm_linux_web_app.api.name, worker = azurerm_linux_function_app.worker.name, sql = nonsensitive(module.sql_sql.resource.fully_qualified_domain_name) }
}
output "principal_ids" {
  value = local.identities
}
