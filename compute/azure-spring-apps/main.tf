terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  spring_name         = "spring-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  app_insights_name   = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "owner" {
  type    = string
  default = "App-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "spring_sku" {
  description = "Azure Spring Apps SKU (Standard or Enterprise)"
  type        = string
  default     = "Standard"
  validation {
    condition     = contains(["Basic", "Standard", "Enterprise"], var.spring_sku)
    error_message = "Must be Basic, Standard, or Enterprise."
  }
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_application_insights" "main" {
  name                = local.app_insights_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "java"
  tags                = local.common_tags
}

# RETIREMENT: 2028-03-31 — Azure Spring Apps is being retired on 31 March 2028.
# Microsoft recommends migrating existing workloads to Azure Container Apps.
# Migration guide: https://learn.microsoft.com/en-us/azure/spring-apps/migration/migrate-to-azure-container-apps-overview
# This resource is kept for existing workload reference only.
resource "azurerm_spring_cloud_service" "main" {
  name                = local.spring_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = var.spring_sku

  config_server_git_setting {
    uri          = "https://github.com/Azure-Samples/piggymetrics-config"
    search_paths = ["services"]
    label        = "main"
  }

  trace {
    connection_string = azurerm_application_insights.main.connection_string
    sample_rate       = 10
  }

  tags = local.common_tags
}

resource "azurerm_spring_cloud_app" "demo" {
  name                = "demo-app"
  resource_group_name = azurerm_resource_group.main.name
  service_name        = azurerm_spring_cloud_service.main.name
  is_public           = true

  identity {
    type = "SystemAssigned"
  }
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "spring_service_id" {
  value = azurerm_spring_cloud_service.main.id
}

output "demo_app_url" {
  value = azurerm_spring_cloud_app.demo.url
}
