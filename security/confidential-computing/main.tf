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
    virtual_machine {
      delete_os_disk_on_deletion = true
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
  vnet_name           = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  subnet_name         = "snet-confidential-${local.resource_suffix}"
  nsg_name            = "nsg-confidential-${local.resource_suffix}"
  vm_name             = "vm-cc-${local.resource_suffix}"
  nic_name            = "nic-cc-${local.resource_suffix}"
  disk_name           = "osdisk-cc-${local.resource_suffix}"
  kv_name             = "kv-${var.project_name}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  managed_identity    = "id-cc-${var.project_name}-${local.resource_suffix}"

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
  default = "Security-Team"
}

variable "cost_center" {
  type    = string
  default = "Security"
}

variable "log_retention_days" {
  type    = number
  default = 90
}

variable "admin_username" {
  type    = string
  default = "azureadmin"
}

variable "admin_password" {
  type      = string
  sensitive = true
  default   = ""
}

variable "ssh_public_key" {
  type    = string
  default = ""
}

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# Log Analytics
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Key Vault for secrets and attestation keys
resource "azurerm_key_vault" "main" {
  name                       = local.kv_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "premium"
  purge_protection_enabled   = true
  soft_delete_retention_days = 90
  enable_rbac_authorization  = true
  tags                       = local.common_tags
}

# User-assigned managed identity for the confidential VM
resource "azurerm_user_assigned_identity" "cc_vm" {
  name                = local.managed_identity
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

# NSG — restrict to management access only
resource "azurerm_network_security_group" "main" {
  name                = local.nsg_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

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

# VNet
resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.10.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "confidential" {
  name                 = local.subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.10.1.0/24"]
}

resource "azurerm_subnet_network_security_group_association" "main" {
  subnet_id                 = azurerm_subnet.confidential.id
  network_security_group_id = azurerm_network_security_group.main.id
}

# NIC for confidential VM
resource "azurerm_network_interface" "main" {
  name                = local.nic_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.confidential.id
    private_ip_address_allocation = "Dynamic"
  }
}

# Confidential VM — DCsv3 series with vTPM and Secure Boot
resource "azurerm_linux_virtual_machine" "confidential" {
  name                  = local.vm_name
  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  size                  = "Standard_DC4s_v3"
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.main.id]
  tags                  = local.common_tags

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key != "" ? var.ssh_public_key : "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQC placeholder-replace-before-deploy"
  }

  os_disk {
    name                     = local.disk_name
    caching                  = "ReadWrite"
    storage_account_type     = "Premium_LRS"
    security_encryption_type = "DiskWithVMGuestState"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-confidential-vm-jammy"
    sku       = "22_04-lts-cvm"
    version   = "latest"
  }

  vtpm_enabled        = true
  secure_boot_enabled = true

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.cc_vm.id]
  }
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "confidential_vm_id" {
  value = azurerm_linux_virtual_machine.confidential.id
}

output "key_vault_id" {
  value = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "managed_identity_principal_id" {
  value = azurerm_user_assigned_identity.cc_vm.principal_id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-confidential-computing"
  target_resource_id         = azurerm_linux_virtual_machine.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

