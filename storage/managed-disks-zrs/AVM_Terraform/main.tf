terraform {
  required_version = ">= 1.9, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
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

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

resource "azurerm_resource_group" "main" {
  name     = "rg-managed-disks-zrs-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "disk" {
  for_each = { os = 128, data = 512 }
  source   = "Azure/avm-res-compute-disk/azurerm"
  version  = "0.5.0"

  name                          = "disk-${each.key}-zrs-${var.environment}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  create_option                 = "Empty"
  storage_account_type          = "Premium_ZRS"
  disk_size_gb                  = each.value
  zone                          = null
  network_access_policy         = "AllowAll"
  public_network_access_enabled = true
  tags                          = local.tags
  enable_telemetry              = var.enable_avm_telemetry
}
