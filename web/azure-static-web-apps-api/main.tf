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
  default = "web-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-WEB-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "static-web-api"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "public"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-swa-api-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_static_web_app" "this" {
  name                = "swa-api-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = "eastus2"
  sku_tier            = "Standard"
  sku_size            = "Standard"
  tags                = local.tags
}

resource "azurerm_application_insights" "this" {
  name                = "appi-swa-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  application_type    = "web"
  tags                = local.tags
}

output "swa_default_hostname" {
  value = azurerm_static_web_app.this.default_host_name
}
