terraform {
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

variable "location" {
  type    = string
  default = "eastus2"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "owner" {
  type    = string
  default = "qa-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-QA-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "load-testing"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-load-test-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_load_test" "this" {
  name                = "alt-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

output "load_test_id" {
  value = azurerm_load_test.this.id
}
