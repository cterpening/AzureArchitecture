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
  default = "ai-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-AI-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "applied-ai"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-applied-ai-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_cognitive_account" "language" {
  name                  = "lang-${var.environment}"
  location              = azurerm_resource_group.this.location
  resource_group_name   = azurerm_resource_group.this.name
  kind                  = "TextAnalytics"
  sku_name              = "S"
  custom_subdomain_name = "lang-${var.environment}"
  tags                  = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_cognitive_account" "vision" {
  name                  = "vision-${var.environment}"
  location              = azurerm_resource_group.this.location
  resource_group_name   = azurerm_resource_group.this.name
  kind                  = "ComputerVision"
  sku_name              = "S1"
  custom_subdomain_name = "vision-${var.environment}"
  tags                  = local.tags

  identity {
    type = "SystemAssigned"
  }
}

output "language_endpoint" {
  value = azurerm_cognitive_account.language.endpoint
}

output "vision_endpoint" {
  value = azurerm_cognitive_account.vision.endpoint
}
