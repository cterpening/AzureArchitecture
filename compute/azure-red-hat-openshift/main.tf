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
  aro_name            = "aro-${var.project_name}-${var.environment}-${local.resource_suffix}"
  vnet_name           = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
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
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Platform"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "vnet_address_space" {
  type    = string
  default = "10.50.0.0/16"
}

variable "master_subnet_prefix" {
  type    = string
  default = "10.50.0.0/23"
}

variable "worker_subnet_prefix" {
  type    = string
  default = "10.50.2.0/23"
}

variable "aro_pull_secret" {
  description = "Red Hat pull secret (JSON string from cloud.redhat.com)"
  type        = string
  sensitive   = true
  default     = "{}"
}

variable "worker_vm_size" {
  type    = string
  default = "Standard_D4s_v3"
}

variable "worker_count" {
  type    = number
  default = 3
}

variable "aro_client_id" {
  description = "Service principal client ID for ARO cluster"
  type        = string
  default     = "00000000-0000-0000-0000-000000000000"
}

variable "aro_client_secret" {
  description = "Service principal client secret for ARO cluster"
  type        = string
  sensitive   = true
  default     = "placeholder"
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

resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_address_space]
  tags                = local.common_tags
}

resource "azurerm_subnet" "master" {
  name                 = "snet-master"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.master_subnet_prefix]

  private_link_service_network_policies_enabled = false
}

resource "azurerm_subnet" "worker" {
  name                 = "snet-worker"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.worker_subnet_prefix]
}

resource "azurerm_redhat_openshift_cluster" "main" {
  name                = local.aro_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  cluster_profile {
    domain      = "${var.project_name}${local.resource_suffix}"
    version     = "4.13.40"
    pull_secret = var.aro_pull_secret
  }

  network_profile {
    pod_cidr     = "10.128.0.0/14"
    service_cidr = "172.30.0.0/16"
  }

  main_profile {
    vm_size   = "Standard_D8s_v3"
    subnet_id = azurerm_subnet.master.id
  }

  worker_profile {
    vm_size      = var.worker_vm_size
    subnet_id    = azurerm_subnet.worker.id
    disk_size_gb = 128
    node_count   = var.worker_count
  }

  api_server_profile {
    visibility = "Public"
  }

  service_principal {
    client_id     = var.aro_client_id
    client_secret = var.aro_client_secret
  }

  ingress_profile {
    visibility = "Public"
  }
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "aro_console_url" {
  value = azurerm_redhat_openshift_cluster.main.console_url
}

output "aro_api_server_url" {
  value = "https://${azurerm_redhat_openshift_cluster.main.cluster_profile[0].domain}.${var.location}.aroapp.io:6443"
}
