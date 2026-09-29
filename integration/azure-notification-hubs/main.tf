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
  default = "CC-INT-003"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "notification-hubs"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-notif-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_notification_hub_namespace" "this" {
  name                = "nhns-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  namespace_type      = "NotificationHub"
  sku_name            = "Free"
  tags                = local.tags
}

resource "azurerm_notification_hub" "this" {
  name                = "nh-${var.environment}"
  namespace_name      = azurerm_notification_hub_namespace.this.name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

output "notification_hub_id" {
  value = azurerm_notification_hub.this.id
}
