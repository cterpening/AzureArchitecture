terraform {
  required_version = ">= 1.3.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "this" {
  name     = "rg-hpccache-${var.environment}"
  location = var.location
  tags     = local.tags
}

variable "location" {
  type    = string
  default = "eastus2"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "owner" {
  type    = string
  default = "hpc-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-HPC-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "hpccache"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_virtual_network" "this" {
  name                = "vnet-hpccache-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "this" {
  name                 = "snet-hpccache"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_hpc_cache" "this" {
  name                = "hpccache-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  cache_size_in_gb    = 3072
  subnet_id           = azurerm_subnet.this.id
  sku_name            = "Standard_2G"
  tags                = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "hpc_cache_id" {
  value = azurerm_hpc_cache.this.id
}
output "hpc_cache_mount_addresses" {
  value = azurerm_hpc_cache.this.mount_addresses
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-hpc-cache"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-hpc-cache"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-hpc-cache"
  target_resource_id         = azurerm_hpc_cache.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

