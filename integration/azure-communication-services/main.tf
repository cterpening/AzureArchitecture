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
  acs_name            = "acs-${var.project_name}-${var.environment}-${local.resource_suffix}"
  email_service_name  = "acsemail-${var.project_name}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"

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

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Azure Communication Services
resource "azurerm_communication_service" "main" {
  name                = local.acs_name
  resource_group_name = azurerm_resource_group.main.name
  data_location       = "United States"
  tags                = local.common_tags
}

# Azure Email Communication Services
resource "azurerm_email_communication_service" "main" {
  name                = local.email_service_name
  resource_group_name = azurerm_resource_group.main.name
  data_location       = "United States"
  tags                = local.common_tags
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "communication_service_id" {
  value = azurerm_communication_service.main.id
}

output "communication_service_primary_connection_string" {
  value     = azurerm_communication_service.main.primary_connection_string
  sensitive = true
}

output "email_service_id" {
  value = azurerm_email_communication_service.main.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
