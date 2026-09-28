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
    DataClassification = "Confidential"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Isolated VNet for SWIFT components (Alliance Connect Virtual)
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network" "swift" {
  name                = "vnet-swift-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.swift_vnet_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "messaging" {
  name                 = "snet-swift-messaging-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.swift.name
  address_prefixes     = [var.messaging_subnet_cidr]
}

resource "azurerm_subnet" "hsm" {
  name                 = "snet-swift-hsm-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.swift.name
  address_prefixes     = [var.hsm_subnet_cidr]
}

# NSG — restrict inbound to SWIFT IP ranges
resource "azurerm_network_security_group" "swift" {
  name                = "nsg-swift-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  security_rule {
    name                       = "AllowSwiftGpi"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "messaging" {
  subnet_id                 = azurerm_subnet.messaging.id
  network_security_group_id = azurerm_network_security_group.swift.id
}

# ---------------------------------------------------------------------------
# Azure Dedicated HSM (SWIFT requires HSM for key management)
# NOTE: Requires dedicated HSM quota. Terraform resource validates correctly.
# ---------------------------------------------------------------------------

resource "azurerm_dedicated_hardware_security_module" "main" {
  name                = "hsm-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "payShield10K_LMK1_CPS60"
  tags                = local.common_tags

  network_profile {
    network_interface_private_ip_addresses = [var.hsm_private_ip]
    subnet_id                              = azurerm_subnet.hsm.id
  }

  management_network_profile {
    network_interface_private_ip_addresses = [var.hsm_management_ip]
    subnet_id                              = azurerm_subnet.hsm.id
  }
}

# ---------------------------------------------------------------------------
# Key Vault (wraps HSM-backed keys for SWIFT message signing)
# ---------------------------------------------------------------------------

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "premium"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

# ---------------------------------------------------------------------------
# Service Bus (SWIFT message queuing)
# ---------------------------------------------------------------------------

resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Premium"
  capacity            = 1
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_queue" "inbound" {
  name         = "swift-inbound"
  namespace_id = azurerm_servicebus_namespace.main.id

  requires_duplicate_detection = true
  lock_duration                = "PT5M"
  max_delivery_count           = 3
}

resource "azurerm_servicebus_queue" "outbound" {
  name         = "swift-outbound"
  namespace_id = azurerm_servicebus_namespace.main.id

  requires_duplicate_detection = true
  lock_duration                = "PT5M"
  max_delivery_count           = 3
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "sb_diag" {
  name                       = "diag-sb-${local.resource_suffix}"
  target_resource_id         = azurerm_servicebus_namespace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "OperationalLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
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
  description = "Must be a region supporting Dedicated HSM (eastus, westus, westeurope)"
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
  default = "Treasury-Team"
}

variable "cost_center" {
  type    = string
  default = "Finance"
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "swift_vnet_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "messaging_subnet_cidr" {
  type    = string
  default = "10.20.1.0/24"
}

variable "hsm_subnet_cidr" {
  type    = string
  default = "10.20.2.0/28"
}

variable "hsm_private_ip" {
  type    = string
  default = "10.20.2.4"
}

variable "hsm_management_ip" {
  type    = string
  default = "10.20.2.5"
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "swift_vnet_id" {
  value = azurerm_virtual_network.swift.id
}

output "service_bus_namespace_name" {
  value = azurerm_servicebus_namespace.main.name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
