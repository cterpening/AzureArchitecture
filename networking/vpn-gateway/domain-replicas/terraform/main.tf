terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 5.16.0"
    }
  }
}
provider "azurerm" {
  features {}
}

variable "resource_group" { type = string }
variable "location" { type = string }
variable "subnet_id" { type = string }
variable "prefix" {
  type    = string
  default = "azdc"
  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9-]{0,11}$", var.prefix))
    error_message = "Use a short Windows computer-name prefix."
  }
}
variable "addresses" {
  description = "Two unallocated static IPv4 addresses in the existing domain-services subnet."
  type        = list(string)
  validation {
    condition     = length(distinct(var.addresses)) == 2 && length(var.addresses) == 2 && alltrue([for address in var.addresses : can(cidrnetmask("${address}/32"))])
    error_message = "Specify two distinct IPv4 addresses."
  }
}
variable "forest_dns" {
  type = list(string)
  validation {
    condition     = length(var.forest_dns) > 0 && alltrue([for ip in var.forest_dns : can(cidrnetmask("${ip}/32")) && !contains(var.addresses, ip)])
    error_message = "Specify existing forest DNS servers reachable across the private link and distinct from the new replicas."
  }
}
variable "serve_dns" {
  description = "Switch guest resolvers to peer, self and source after both domain promotions and replication checks."
  type        = bool
  default     = false
}
variable "admin_username" { type = string }
variable "admin_password" {
  description = "Local bootstrap credential. Use a protected backend and secret injection."
  type        = string
  sensitive   = true
}
variable "workspace_id" { type = string }
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "environment" { type = string }
variable "data_classification" {
  type    = string
  default = "Confidential"
}
locals {
  tags     = { Environment = var.environment, Workload = "domain-replicas", ManagedBy = "Terraform", Owner = var.owner, CostCenter = var.cost_center, DataClassification = var.data_classification }
  replicas = { for i in range(2) : "${var.prefix}${i + 1}" => { zone = tostring(i + 1), ip = var.addresses[i], peer = var.addresses[1 - i] } }
}

resource "azurerm_network_interface" "dc" {
  for_each            = local.replicas
  name                = "nic-${each.key}"
  location            = var.location
  resource_group_name = var.resource_group
  dns_servers         = var.serve_dns ? concat([each.value.peer, each.value.ip], var.forest_dns) : var.forest_dns
  tags                = local.tags
  ip_configuration {
    name                          = "private"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.ip
  }
}
resource "azurerm_windows_virtual_machine" "dc" {
  for_each              = local.replicas
  name                  = each.key
  computer_name         = each.key
  location              = var.location
  resource_group_name   = var.resource_group
  zone                  = each.value.zone
  size                  = "Standard_D2s_v5"
  admin_username        = var.admin_username
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.dc[each.key].id]
  identity { type = "SystemAssigned" }
  tags = local.tags
  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-g2"
    version   = "latest"
  }
  os_disk {
    storage_account_type = "Premium_LRS"
    caching              = "ReadWrite"
  }
  boot_diagnostics {}
}
resource "azurerm_managed_disk" "directory" {
  for_each             = local.replicas
  name                 = "ntds-${each.key}"
  resource_group_name  = var.resource_group
  location             = var.location
  zone                 = each.value.zone
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = 64
  tags                 = local.tags
}
resource "azurerm_virtual_machine_data_disk_attachment" "directory" {
  for_each           = local.replicas
  virtual_machine_id = azurerm_windows_virtual_machine.dc[each.key].id
  managed_disk_id    = azurerm_managed_disk.directory[each.key].id
  lun                = 0
  caching            = "None"
}
resource "azurerm_monitor_diagnostic_setting" "dc" {
  for_each                   = local.replicas
  name                       = "platform-metrics"
  target_resource_id         = azurerm_windows_virtual_machine.dc[each.key].id
  log_analytics_workspace_id = var.workspace_id
  enabled_metric { category = "AllMetrics" }
}
output "client_dns_servers" { value = var.addresses }
