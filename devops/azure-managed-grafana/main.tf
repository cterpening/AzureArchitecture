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
  default = "ops-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-OPS-003"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "managed-grafana"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-grafana-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_dashboard_grafana" "this" {
  name                              = "grafana-${var.environment}"
  resource_group_name               = azurerm_resource_group.this.name
  location                          = azurerm_resource_group.this.location
  api_key_enabled                   = true
  deterministic_outbound_ip_enabled = true
  public_network_access_enabled     = true
  tags                              = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_monitor_workspace" "this" {
  name                = "amw-grafana-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

output "grafana_endpoint" {
  value = azurerm_dashboard_grafana.this.endpoint
}
