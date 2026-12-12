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

variable "resource_group_name" {
  type        = string
  description = "Existing dedicated resource group for the Cloud PC network and NICs."
}
variable "windows_365_principal_id" {
  type        = string
  description = "Tenant-specific object ID of the Windows 365 first-party enterprise application."
}
variable "vnet_prefix" {
  type    = string
  default = "10.42.0.0/16"
}
variable "cloud_pc_prefix" {
  type    = string
  default = "10.42.1.0/24"
}
variable "assign_subscription_reader" {
  type        = bool
  default     = true
  description = "Set false when Windows 365 already has subscription Reader."
}
variable "dns_servers" {
  type    = list(string)
  default = []
}
data "azurerm_resource_group" "cloud" { name = var.resource_group_name }
data "azurerm_client_config" "current" {}
resource "azurerm_virtual_network" "cloud" {
  name                = "vnet-cloud-pc"
  location            = data.azurerm_resource_group.cloud.location
  resource_group_name = var.resource_group_name
  address_space       = [var.vnet_prefix]
  dns_servers         = var.dns_servers
}
resource "azurerm_public_ip" "egress" {
  name                = "pip-cloud-pc-egress"
  resource_group_name = var.resource_group_name
  location            = data.azurerm_resource_group.cloud.location
  allocation_method   = "Static"
  sku                 = "Standard"
}
resource "azurerm_nat_gateway" "egress" {
  name                = "nat-cloud-pc"
  location            = data.azurerm_resource_group.cloud.location
  resource_group_name = var.resource_group_name
  sku_name            = "Standard"
}
resource "azurerm_nat_gateway_public_ip_association" "egress" {
  nat_gateway_id       = azurerm_nat_gateway.egress.id
  public_ip_address_id = azurerm_public_ip.egress.id
}
resource "azurerm_subnet" "cloud" {
  name                            = "snet-cloud-pc"
  resource_group_name             = var.resource_group_name
  virtual_network_name            = azurerm_virtual_network.cloud.name
  address_prefixes                = [var.cloud_pc_prefix]
  default_outbound_access_enabled = false
}
resource "azurerm_subnet_nat_gateway_association" "egress" {
  subnet_id      = azurerm_subnet.cloud.id
  nat_gateway_id = azurerm_nat_gateway.egress.id
}
locals {
  subscription_scope = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  scopes = {
    reader  = { role = "Reader", id = local.subscription_scope }
    network = { role = "Windows 365 Network User", id = azurerm_virtual_network.cloud.id }
    nics    = { role = "Windows 365 Network Interface Contributor", id = data.azurerm_resource_group.cloud.id }
  }
}
resource "azurerm_role_assignment" "windows_365" {
  for_each             = { for key, scope in local.scopes : key => scope if key != "reader" || var.assign_subscription_reader }
  scope                = each.value.id
  role_definition_name = each.value.role
  principal_id         = var.windows_365_principal_id
  principal_type       = "ServicePrincipal"
}
output "network" {
  description = "Supply the JSON object to cloud_pc.py."
  value = {
    subscriptionId   = data.azurerm_client_config.current.subscription_id
    resourceGroupId  = data.azurerm_resource_group.cloud.id
    virtualNetworkId = azurerm_virtual_network.cloud.id
    subnetId         = azurerm_subnet.cloud.id
  }
}
