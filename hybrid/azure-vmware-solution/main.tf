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
  features {}
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

# ---------------------------------------------------------------------------
# Log Analytics (monitoring for AVS)
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Azure VMware Solution Private Cloud
# NOTE: Requires quota approval and AV36/AV36P hosts in the target region.
#       Deployment is ~4 hours. Not deployable in a standard sandbox subscription.
#       This resource definition validates correctly and documents the pattern.
# ---------------------------------------------------------------------------

resource "azurerm_vmware_private_cloud" "main" {
  name                = "avs-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = var.avs_sku
  tags                = local.common_tags

  management_cluster {
    size = var.management_cluster_size
  }

  network_subnet_cidr = var.network_subnet_cidr
}

# ---------------------------------------------------------------------------
# ExpressRoute Authorization Key (for on-premises connectivity)
# ---------------------------------------------------------------------------

resource "azurerm_vmware_express_route_authorization" "main" {
  name             = "er-auth-${local.resource_suffix}"
  private_cloud_id = azurerm_vmware_private_cloud.main.id
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "prod"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type        = string
  default     = "eastus"
  description = "Must be a region with AVS quota approved"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "log_retention_days" {
  type    = number
  default = 90
}

variable "owner" {
  type    = string
  default = "Infra-Team"
}

variable "cost_center" {
  type    = string
  default = "Infrastructure"
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "avs_sku" {
  type        = string
  default     = "av36"
  description = "AVS host SKU: av36 or av36p"
}

variable "management_cluster_size" {
  type        = number
  default     = 3
  description = "Minimum 3 hosts for management cluster"
}

variable "network_subnet_cidr" {
  type        = string
  default     = "192.168.48.0/22"
  description = "Non-overlapping /22 for AVS management network"
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "avs_private_cloud_id" {
  value = azurerm_vmware_private_cloud.main.id
}

output "express_route_authorization_key" {
  value     = azurerm_vmware_express_route_authorization.main.express_route_authorization_key
  sensitive = true
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
