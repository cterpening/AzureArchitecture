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
  default = "integration-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-INT-002"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "service-bus-geo-dr"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "primary" {
  name     = "rg-sb-primary-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = "rg-sb-secondary-${var.environment}"
  location = "westus2"
  tags     = local.tags
}

resource "azurerm_servicebus_namespace" "primary" {
  name                = "sbns-primary-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  sku                 = "Premium"
  capacity            = 1
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_namespace" "secondary" {
  name                = "sbns-secondary-${var.environment}"
  location            = azurerm_resource_group.secondary.location
  resource_group_name = azurerm_resource_group.secondary.name
  sku                 = "Premium"
  capacity            = 1
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_namespace_disaster_recovery_config" "this" {
  name                 = "sbdr-${var.environment}"
  primary_namespace_id = azurerm_servicebus_namespace.primary.id
  partner_namespace_id = azurerm_servicebus_namespace.secondary.id
}

output "primary_endpoint" {
  value = azurerm_servicebus_namespace.primary.endpoint
}
