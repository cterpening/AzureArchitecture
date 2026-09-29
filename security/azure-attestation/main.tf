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
  default = "security-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-SEC-003"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "attestation"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "confidential"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-attest-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_attestation_provider" "this" {
  name                = "attest${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

output "attestation_uri" {
  value = azurerm_attestation_provider.this.attestation_uri
}
