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
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,8}$", var.prefix))
    error_message = "Use a short DNS-compatible prefix so Windows computer names stay within 15 characters."
  }
}
variable "web_subnet_id" { type = string }
variable "app_subnet_id" { type = string }
variable "frontend_ip" { type = string }
variable "zones" {
  type    = list(string)
  default = ["1", "2"]
  validation {
    condition     = length(var.zones) == 2 && length(toset(var.zones)) == 2
    error_message = "Place each MinRole pair in distinct availability zones."
  }
}
variable "admin_username" { type = string }
variable "admin_password" {
  type      = string
  sensitive = true
}
variable "log_analytics_workspace_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({ Environment = "Production", Workload = "SharePoint", ManagedBy = "Terraform", Owner = "Collaboration", CostCenter = "IT", DataClassification = "Internal" }, var.tags)
  nodes = {
    web1 = { role = "WebFrontEndWithDistributedCache", subnet = var.web_subnet_id, zone = var.zones[0] }
    web2 = { role = "WebFrontEndWithDistributedCache", subnet = var.web_subnet_id, zone = var.zones[1] }
    app1 = { role = "ApplicationWithSearch", subnet = var.app_subnet_id, zone = var.zones[0] }
    app2 = { role = "ApplicationWithSearch", subnet = var.app_subnet_id, zone = var.zones[1] }
  }
}
resource "azurerm_lb" "web" {
  name                = "${var.prefix}-web"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "Standard"
  frontend_ip_configuration {
    name                          = "private"
    subnet_id                     = var.web_subnet_id
    private_ip_address            = var.frontend_ip
    private_ip_address_allocation = "Static"
    zones                         = ["1", "2", "3"]
  }
  tags = local.tags
}
resource "azurerm_lb_backend_address_pool" "web" {
  name            = "web"
  loadbalancer_id = azurerm_lb.web.id
}
resource "azurerm_lb_probe" "web" {
  name            = "https"
  loadbalancer_id = azurerm_lb.web.id
  protocol        = "Tcp"
  port            = 443
}
resource "azurerm_lb_rule" "web" {
  name                           = "https"
  loadbalancer_id                = azurerm_lb.web.id
  frontend_ip_configuration_name = "private"
  protocol                       = "Tcp"
  frontend_port                  = 443
  backend_port                   = 443
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.web.id]
  probe_id                       = azurerm_lb_probe.web.id
  disable_outbound_snat          = true
}
resource "azurerm_network_interface" "farm" {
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
resource "azurerm_network_interface_backend_address_pool_association" "web" {
  for_each                = toset(["web1", "web2"])
  network_interface_id    = azurerm_network_interface.farm[each.key].id
  ip_configuration_name   = "private"
  backend_address_pool_id = azurerm_lb_backend_address_pool.web.id
}
resource "azurerm_windows_virtual_machine" "farm" {
  for_each              = local.nodes
  name                  = "${var.prefix}-${each.key}"
  location              = var.location
  resource_group_name   = var.resource_group_name
  zone                  = each.value.zone
  size                  = "Standard_D8s_v5"
  admin_username        = var.admin_username
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.farm[each.key].id]
  identity { type = "SystemAssigned" }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-g2"
    version   = "latest"
  }
  boot_diagnostics {}
  tags = merge(local.tags, { SharePointMinRole = each.value.role })
}
resource "azurerm_monitor_diagnostic_setting" "lb" {
  name                       = "sharepoint-web"
  target_resource_id         = azurerm_lb.web.id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_metric { category = "AllMetrics" }
}
output "host_roles" { value = { for key, node in local.nodes : azurerm_windows_virtual_machine.farm[key].name => node.role } }
output "private_site_ip" { value = var.frontend_ip }
