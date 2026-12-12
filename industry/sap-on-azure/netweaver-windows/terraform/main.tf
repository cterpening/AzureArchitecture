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

variable "prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{0,6}$", var.prefix))
    error_message = "Use one to seven lowercase letters or digits, starting with a letter."
  }
}
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "layout" {
  type = object({
    app_subnet_id = string
    db_subnet_id  = string
    ascs_ip       = string
    ers_ip        = string
    sql_ip        = string
    zones         = list(string)
  })
  validation {
    condition = (lower(var.layout.app_subnet_id) != lower(var.layout.db_subnet_id) &&
      length(var.layout.zones) == 2 && length(distinct(var.layout.zones)) == 2 &&
      alltrue([for z in var.layout.zones : contains(["1", "2", "3"], z)]) &&
      length(distinct([var.layout.ascs_ip, var.layout.ers_ip, var.layout.sql_ip])) == 3 &&
    alltrue([for ip in [var.layout.ascs_ip, var.layout.ers_ip, var.layout.sql_ip] : can(cidrnetmask("${ip}/32"))]))
    error_message = "Supply distinct app and database subnets, two availability zones and three distinct IPv4 addresses."
  }
}
variable "profiles" {
  description = "Immutable generalized Windows gallery image and site-approved VM size per tier."
  type        = map(object({ image_id = string, size = string }))
  validation {
    condition = toset(keys(var.profiles)) == toset(["central", "app", "sql"]) && alltrue([for p in values(var.profiles) :
    can(regex("(?i)^/subscriptions/[^/]+/resourcegroups/[^/]+/providers/microsoft[.]compute/galleries/[^/]+/images/[^/]+/versions/[0-9]+[.][0-9]+[.][0-9]+$", p.image_id)) && length(trimspace(p.size)) > 0])
    error_message = "Supply central, app and sql profiles, each with a VM size and numeric gallery image version."
  }
}
variable "admin_username" { type = string }
variable "admin_password" {
  type      = string
  sensitive = true
}
variable "log_analytics_workspace_id" { type = string }
variable "sql_disk_gib" {
  type = object({ data = number, log = number })
  validation {
    condition     = alltrue([for v in values(var.sql_disk_gib) : v >= 4 && v <= 32767 && v == floor(v)])
    error_message = "Supply whole disk capacities between 4 and 32767 GiB."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags  = merge({ Environment = "Production", Workload = "SAP-NetWeaver", ManagedBy = "Terraform", Owner = "SAPBasis", CostCenter = "ERP", DataClassification = "Confidential" }, var.tags)
  tiers = { central = var.layout.app_subnet_id, app = var.layout.app_subnet_id, sql = var.layout.db_subnet_id }
  nodes = merge([for tier, subnet in local.tiers : { for i, z in var.layout.zones : "${tier}${i + 1}" => { tier = tier, subnet = subnet, zone = z } }]...)
  pools = toset(["central", "sql"])
  listeners = {
    ascs = { tier = "central", ip = var.layout.ascs_ip, probe = 62000, port = 0, protocol = "All" }
    ers  = { tier = "central", ip = var.layout.ers_ip, probe = 62001, port = 0, protocol = "All" }
    sql  = { tier = "sql", ip = var.layout.sql_ip, probe = 59999, port = 1433, protocol = "Tcp" }
  }
  disks = merge([for name, node in local.nodes : { for lun, kind in ["data", "log"] : "${name}-${kind}" => { node = name, zone = node.zone, kind = kind, lun = lun } } if node.tier == "sql"]...)
}
resource "azurerm_lb" "tier" {
  for_each            = local.pools
  name                = "${var.prefix}-${each.key}-lb"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "Standard"
  dynamic "frontend_ip_configuration" {
    for_each = { for k, v in local.listeners : k => v if v.tier == each.key }
    content {
      name                          = frontend_ip_configuration.key
      subnet_id                     = local.tiers[each.key]
      private_ip_address_allocation = "Static"
      private_ip_address            = frontend_ip_configuration.value.ip
      zones                         = ["1", "2", "3"]
    }
  }
  tags = local.tags
}
resource "azurerm_lb_backend_address_pool" "tier" {
  for_each        = local.pools
  name            = each.key
  loadbalancer_id = azurerm_lb.tier[each.key].id
}
resource "azurerm_lb_probe" "listener" {
  for_each        = local.listeners
  name            = each.key
  loadbalancer_id = azurerm_lb.tier[each.value.tier].id
  protocol        = "Tcp"
  port            = each.value.probe
}
resource "azurerm_lb_rule" "listener" {
  for_each                       = local.listeners
  name                           = each.key
  loadbalancer_id                = azurerm_lb.tier[each.value.tier].id
  frontend_ip_configuration_name = each.key
  protocol                       = each.value.protocol
  frontend_port                  = each.value.port
  backend_port                   = each.value.port
  floating_ip_enabled            = true
  disable_outbound_snat          = true
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.tier[each.value.tier].id]
  probe_id                       = azurerm_lb_probe.listener[each.key].id
}
resource "azurerm_monitor_diagnostic_setting" "lb" {
  for_each                   = local.pools
  name                       = "availability"
  target_resource_id         = azurerm_lb.tier[each.key].id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_metric { category = "AllMetrics" }
}
resource "azurerm_network_interface" "host" {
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
resource "azurerm_network_interface_backend_address_pool_association" "cluster" {
  for_each                = { for k, v in local.nodes : k => v if contains(local.pools, v.tier) }
  network_interface_id    = azurerm_network_interface.host[each.key].id
  ip_configuration_name   = "private"
  backend_address_pool_id = azurerm_lb_backend_address_pool.tier[each.value.tier].id
}
resource "azurerm_windows_virtual_machine" "host" {
  for_each              = local.nodes
  name                  = "${var.prefix}-${each.key}"
  location              = var.location
  resource_group_name   = var.resource_group_name
  zone                  = each.value.zone
  size                  = var.profiles[each.value.tier].size
  source_image_id       = var.profiles[each.value.tier].image_id
  admin_username        = var.admin_username
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.host[each.key].id]
  identity { type = "SystemAssigned" }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  boot_diagnostics {}
  tags = merge(local.tags, { SAPRole = each.value.tier })
}
resource "azurerm_managed_disk" "sql" {
  for_each             = local.disks
  name                 = "${var.prefix}-${each.key}"
  location             = var.location
  resource_group_name  = var.resource_group_name
  zone                 = each.value.zone
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.sql_disk_gib[each.value.kind]
  tags                 = local.tags
}
resource "azurerm_virtual_machine_data_disk_attachment" "sql" {
  for_each           = local.disks
  managed_disk_id    = azurerm_managed_disk.sql[each.key].id
  virtual_machine_id = azurerm_windows_virtual_machine.host[each.value.node].id
  lun                = each.value.lun
  caching            = each.value.kind == "data" ? "ReadOnly" : "None"
}
output "hosts" { value = { for k, v in local.nodes : azurerm_windows_virtual_machine.host[k].name => v.tier } }
output "listeners" { value = { for k, v in local.listeners : k => v.ip } }
