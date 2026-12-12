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
variable "name" { type = string }
variable "address_space" { type = string }
variable "gateway_cidr" {
  type = string
  validation {
    condition     = try(cidrnetmask(var.gateway_cidr) != "0.0.0.0" && cidrhost(var.gateway_cidr, 0) == split("/", var.gateway_cidr)[0] && tonumber(split("/", var.gateway_cidr)[1]) >= 24, false)
    error_message = "Supply a network-aligned IPv4 tier prefix of /24 or smaller."
  }
}
variable "web_cidr" {
  type = string
  validation {
    condition     = try(cidrnetmask(var.web_cidr) != "0.0.0.0" && cidrhost(var.web_cidr, 0) == split("/", var.web_cidr)[0] && tonumber(split("/", var.web_cidr)[1]) >= 24, false)
    error_message = "Supply a network-aligned IPv4 tier prefix of /24 or smaller."
  }
}
variable "enterprise_cidr" {
  type = string
  validation {
    condition     = try(cidrnetmask(var.enterprise_cidr) != "0.0.0.0" && cidrhost(var.enterprise_cidr, 0) == split("/", var.enterprise_cidr)[0] && tonumber(split("/", var.enterprise_cidr)[1]) >= 24, false)
    error_message = "Supply a network-aligned IPv4 tier prefix of /24 or smaller."
  }
}
variable "database_cidr" {
  type = string
  validation {
    condition     = try(cidrnetmask(var.database_cidr) != "0.0.0.0" && cidrhost(var.database_cidr, 0) == split("/", var.database_cidr)[0] && tonumber(split("/", var.database_cidr)[1]) >= 24, false)
    error_message = "Supply a network-aligned IPv4 tier prefix of /24 or smaller."
  }
}
variable "enterprise_port" {
  type = number
  validation {
    condition     = var.enterprise_port >= 1 && var.enterprise_port <= 65535 && floor(var.enterprise_port) == var.enterprise_port
    error_message = "Supply the TCP listener used by the site's Teamcenter enterprise service."
  }
}
variable "log_analytics_workspace_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({ Environment = "Production", Workload = "Teamcenter", ManagedBy = "Terraform", Owner = "Engineering", CostCenter = "PLM", DataClassification = "Confidential" }, var.tags)
  tiers = {
    web        = { subnet = var.web_cidr, source = var.gateway_cidr, port = 443 }
    enterprise = { subnet = var.enterprise_cidr, source = var.web_cidr, port = var.enterprise_port }
    database   = { subnet = var.database_cidr, source = var.enterprise_cidr, port = 1433 }
  }
}
resource "azurerm_virtual_network" "spoke" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.address_space]
  tags                = local.tags
}
resource "azurerm_subnet" "tier" {
  for_each             = local.tiers
  name                 = each.key
  virtual_network_name = azurerm_virtual_network.spoke.name
  resource_group_name  = var.resource_group_name
  address_prefixes     = [each.value.subnet]
}
resource "azurerm_network_security_group" "tier" {
  for_each            = local.tiers
  name                = "${var.name}-${each.key}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags
  security_rule {
    name                       = "AllowTeamcenterCaller"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = tostring(each.value.port)
    source_address_prefix      = each.value.source
    destination_address_prefix = each.value.subnet
  }
  security_rule {
    name                       = "DenyOtherCallers"
    priority                   = 210
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = tostring(each.value.port)
    source_address_prefix      = "*"
    destination_address_prefix = each.value.subnet
  }
}
resource "azurerm_subnet_network_security_group_association" "tier" {
  for_each                  = local.tiers
  subnet_id                 = azurerm_subnet.tier[each.key].id
  network_security_group_id = azurerm_network_security_group.tier[each.key].id
}
resource "azurerm_user_assigned_identity" "network_observer" {
  name                = "${var.name}-network-observer"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags
}
resource "azurerm_role_assignment" "network_observer" {
  scope                = azurerm_virtual_network.spoke.id
  role_definition_name = "Reader"
  principal_type       = "ServicePrincipal"
  principal_id         = azurerm_user_assigned_identity.network_observer.principal_id
}
resource "azurerm_monitor_diagnostic_setting" "nsg" {
  for_each                   = local.tiers
  name                       = "tier-security"
  target_resource_id         = azurerm_network_security_group.tier[each.key].id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_log { category_group = "allLogs" }
}
output "tier_subnet_ids" { value = { for key, subnet in azurerm_subnet.tier : key => subnet.id } }
