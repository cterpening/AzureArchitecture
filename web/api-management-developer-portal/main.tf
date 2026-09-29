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
  name     = "rg-apim-portal-${var.environment}"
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
  default = "api-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-API-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "apim-portal"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_api_management" "this" {
  name                = "apim-portal-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  publisher_name      = "Contoso API Team"
  publisher_email     = var.owner
  sku_name            = "Developer_1"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "apim_id" {
  value = azurerm_api_management.this.id
}
output "apim_gateway_url" {
  value = azurerm_api_management.this.gateway_url
}
output "apim_developer_portal_url" {
  value = azurerm_api_management.this.developer_portal_url
}
output "apim_principal_id" {
  value = azurerm_api_management.this.identity[0].principal_id
}
