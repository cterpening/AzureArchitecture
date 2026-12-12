terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "5.16.0"
    }
  }
}
provider "azurerm" {
  features {}
}
variable "prefix" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "app_subnet_id" { type = string }
variable "database_subnet_id" { type = string }
variable "observer_subnet_id" { type = string }
variable "zones" {
  type    = list(string)
  default = ["1", "2"]
  validation {
    condition     = length(var.zones) == 2 && length(distinct(var.zones)) == 2
    error_message = "The SAP and Oracle pairs must span two distinct zones."
  }
}
variable "profiles" {
  description = "Site-certified Linux gallery image versions and Azure VM sizes for each role."
  type        = map(object({ image_id = string, size = string }))
  validation {
    condition = toset(keys(var.profiles)) == toset(["dispatcher", "application", "central", "database", "observer"]) && alltrue([for p in values(var.profiles) :
    can(regex("(?i)^/subscriptions/[^/]+/resourcegroups/[^/]+/providers/microsoft[.]compute/galleries/[^/]+/images/[^/]+/versions/[0-9]+[.][0-9]+[.][0-9]+$", p.image_id)) && p.size != ""])
    error_message = "Supply the dispatcher, application, central, database and observer sizes and immutable gallery image IDs."
  }
}
variable "ssh_public_key" { type = string }
variable "admin_username" {
  type    = string
  default = "sapops"
}
variable "disk_gib" {
  type = object({ data = number, redo_a = number, redo_b = number, recovery = number })
  validation {
    condition     = alltrue([for n in values(var.disk_gib) : n >= 4 && n <= 32767 && floor(n) == n])
    error_message = "Choose positive whole Premium SSD capacities from 4 to 32767 GiB."
  }
}
variable "log_analytics_workspace_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags       = merge({ Environment = "Production", Workload = "SAP-Oracle", ManagedBy = "Terraform", Owner = "SAPBasis", CostCenter = "ERP", DataClassification = "Confidential" }, var.tags)
  roles      = { dispatcher = var.app_subnet_id, application = var.app_subnet_id, central = var.app_subnet_id, database = var.database_subnet_id, observer = var.observer_subnet_id }
  nodes      = merge([for role, subnet in local.roles : { for i, zone in var.zones : "${role}-${i + 1}" => { role = role, subnet = subnet, zone = zone } }]...)
  disk_names = ["data", "redo_a", "redo_b", "recovery"]
  disks      = merge([for i, zone in var.zones : { for lun, kind in local.disk_names : "${i + 1}-${kind}" => { node = "database-${i + 1}", zone = zone, kind = kind, lun = lun } }]...)
}
resource "azurerm_network_interface" "host" {
  lifecycle {
    precondition {
      condition     = length(toset([lower(var.app_subnet_id), lower(var.database_subnet_id), lower(var.observer_subnet_id)])) == 3
      error_message = "Use separate application, database and Data Guard observer subnets."
    }
  }
  for_each            = local.nodes
  name                = "${var.prefix}-${each.key}-nic"
  location            = var.location
  resource_group_name = var.resource_group_name
  ip_configuration {
    name                          = "private"
    subnet_id                     = each.value.subnet
    private_ip_address_allocation = "Dynamic"
  }
  tags = local.tags
}
resource "azurerm_linux_virtual_machine" "host" {
  for_each                        = local.nodes
  name                            = "${var.prefix}-${each.key}"
  resource_group_name             = var.resource_group_name
  location                        = var.location
  zone                            = each.value.zone
  size                            = var.profiles[each.value.role].size
  source_image_id                 = var.profiles[each.value.role].image_id
  admin_username                  = var.admin_username
  disable_password_authentication = true
  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }
  network_interface_ids = [azurerm_network_interface.host[each.key].id]
  identity { type = "SystemAssigned" }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  boot_diagnostics {}
  tags = merge(local.tags, { SAPRole = each.value.role })
}
resource "azurerm_managed_disk" "oracle" {
  for_each             = local.disks
  name                 = "${var.prefix}-${replace(each.key, "_", "-")}"
  resource_group_name  = var.resource_group_name
  location             = var.location
  zone                 = each.value.zone
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.disk_gib[each.value.kind]
  tags                 = merge(local.tags, { OracleDisk = each.value.kind })
}
resource "azurerm_virtual_machine_data_disk_attachment" "oracle" {
  for_each           = local.disks
  managed_disk_id    = azurerm_managed_disk.oracle[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.host[each.value.node].id
  lun                = each.value.lun
  caching            = "None"
}
resource "azurerm_monitor_diagnostic_setting" "host_metrics" {
  for_each                   = local.nodes
  name                       = "sap-oracle"
  target_resource_id         = azurerm_linux_virtual_machine.host[each.key].id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_metric { category = "AllMetrics" }
}
output "host_ids" { value = { for key, vm in azurerm_linux_virtual_machine.host : key => vm.id } }
output "oracle_disk_luns" { value = { for lun, kind in local.disk_names : kind => lun } }
