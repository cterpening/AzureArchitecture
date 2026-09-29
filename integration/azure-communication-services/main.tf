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
  name     = "rg-acs-${var.environment}"
  location = var.location
  tags     = local.tags
}

variable "location" {
  type    = string
  default = "eastus"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "owner" {
  type    = string
  default = "comms-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-COMMS-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "acs"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_communication_service" "this" {
  name                = "acs-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  data_location       = "United States"
  tags                = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "communication_service_id" {
  value = azurerm_communication_service.this.id
}
output "communication_service_name" {
  value = azurerm_communication_service.this.name
}
