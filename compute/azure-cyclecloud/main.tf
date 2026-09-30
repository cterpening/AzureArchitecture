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
  name     = "rg-cyclecloud-${var.environment}"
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
    Workload           = "cyclecloud"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

# CycleCloud is deployed as a VM with marketplace image
# Storage account for CycleCloud locker (job scripts/data)
resource "azurerm_storage_account" "this" {
  name                     = "stcc${var.environment}${substr(md5(var.environment), 0, 6)}"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_container" "locker" {
  name                  = "cyclecloud-locker"
  storage_account_name  = azurerm_storage_account.this.name
  container_access_type = "private"
}

# VNet for CycleCloud and compute nodes
resource "azurerm_virtual_network" "this" {
  name                = "vnet-cyclecloud-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "cyclecloud" {
  name                 = "snet-cyclecloud"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_subnet" "compute" {
  name                 = "snet-compute"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.2.0/24"]
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "storage_account_id" {
  value = azurerm_storage_account.this.id
}
output "vnet_id" {
  value = azurerm_virtual_network.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-cyclecloud"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-cyclecloud"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-cyclecloud"
  target_resource_id         = azurerm_storage_account.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

