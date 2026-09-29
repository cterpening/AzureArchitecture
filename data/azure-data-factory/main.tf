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
  name     = "rg-adf-${var.environment}"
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
  default = "data-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-DATA-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "adf"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_data_factory" "this" {
  name                = "adf-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "data_factory_id" {
  value = azurerm_data_factory.this.id
}

output "data_factory_principal_id" {
  value = azurerm_data_factory.this.identity[0].principal_id
}
