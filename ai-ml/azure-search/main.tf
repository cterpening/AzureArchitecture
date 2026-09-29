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
  name     = "rg-aisearch-${var.environment}"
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
  default = "ai-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-AI-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "aisearch"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_search_service" "this" {
  name                = "srch-${var.environment}-${substr(md5("aisearch"), 0, 6)}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "standard"
  replica_count       = 1
  partition_count     = 1

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "search_service_id" {
  value = azurerm_search_service.this.id
}
output "search_service_name" {
  value = azurerm_search_service.this.name
}
output "search_principal_id" {
  value = azurerm_search_service.this.identity[0].principal_id
}
