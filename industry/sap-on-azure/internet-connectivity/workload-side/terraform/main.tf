terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "site" {
  type = object({
    name                 = string, region = string, resource_group = string, hub_vnet_id = string,
    production_subnet_id = string, production_subnet_cidr = string, perimeter_network = string, perimeter_cidr = string,
    firewall_private_ip  = string, vendor_networks = list(string), sap_app_ips = list(string), dispatchers = list(string),
    router_ip            = string, connector_ip = string, workspace_id = string, size = string,
    gallery_image_ids    = object({ dispatcher = string, router = string, connector = string })
  })
  validation {
    condition = (
      length(var.site.dispatchers) == 2 && length(distinct(var.site.dispatchers)) == 2 &&
      var.site.router_ip != var.site.connector_ip && length(var.site.sap_app_ips) > 0 &&
      length(var.site.vendor_networks) > 0 && alltrue([for cidr in var.site.vendor_networks : can(cidrhost(cidr, 0)) && try(tonumber(split("/", cidr)[1]) > 0, false)]) &&
      alltrue([for id in values(var.site.gallery_image_ids) : can(regex("(?i)/galleries/[^/]+/images/[^/]+/versions/[0-9]+[.][0-9]+[.][0-9]+$", id))]) &&
      alltrue([for pair in concat([for ip in var.site.dispatchers : [ip, var.site.production_subnet_cidr]], [[var.site.router_ip, var.site.perimeter_cidr], [var.site.connector_ip, var.site.perimeter_cidr]]) : try(cidrhost("${pair[0]}/${split("/", pair[1])[1]}", 0) == cidrhost(pair[1], 0) && !contains([for i in [0, 1, 2, 3, -1] : cidrhost(pair[1], i)], pair[0]), false)])
    )
    error_message = "Select two unique dispatchers, valid usable subnet addresses, limited vendor prefixes and pinned generalized SAP image versions."
  }
}
variable "ssh_public_key" {
  type        = string
  description = "Public key for the sapadmin OS account."
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  s = var.site
  tags = merge({
    Environment        = "prod"
    Workload           = "SAPInternet"
    ManagedBy          = "Terraform"
    Owner              = "SAP Basis"
    CostCenter         = "EnterpriseApps"
    DataClassification = "Confidential"
  }, var.tags)
  nodes = {
    dispatcher1 = { role = "dispatcher", zone = "1", ip = local.s.dispatchers[0] }
    dispatcher2 = { role = "dispatcher", zone = "2", ip = local.s.dispatchers[1] }
    router      = { role = "router", zone = "1", ip = local.s.router_ip }
    connector   = { role = "connector", zone = "2", ip = local.s.connector_ip }
  }
}
resource "azurerm_virtual_network" "perimeter" {
  name                = local.s.perimeter_network
  location            = local.s.region
  resource_group_name = local.s.resource_group
  address_space       = [local.s.perimeter_cidr]
  tags                = local.tags
}
resource "azurerm_subnet" "perimeter" {
  name                            = "sap-perimeter"
  resource_group_name             = local.s.resource_group
  virtual_network_name            = azurerm_virtual_network.perimeter.name
  address_prefixes                = [local.s.perimeter_cidr]
  default_outbound_access_enabled = false
}
resource "azurerm_virtual_network_peering" "hub" {
  name                      = "to-hub"
  resource_group_name       = local.s.resource_group
  virtual_network_name      = azurerm_virtual_network.perimeter.name
  remote_virtual_network_id = local.s.hub_vnet_id
  allow_forwarded_traffic   = true
  allow_gateway_transit     = false
  use_remote_gateways       = false
}
resource "azurerm_route_table" "perimeter" {
  name                = "${local.s.name}-perimeter"
  resource_group_name = local.s.resource_group
  location            = local.s.region
  tags                = local.tags
  dynamic "route" {
    for_each = { internet = "0.0.0.0/0", production = local.s.production_subnet_cidr }
    content {
      name                   = route.key
      address_prefix         = route.value
      next_hop_type          = "VirtualAppliance"
      next_hop_in_ip_address = local.s.firewall_private_ip
    }
  }
}
resource "azurerm_subnet_route_table_association" "perimeter" {
  subnet_id      = azurerm_subnet.perimeter.id
  route_table_id = azurerm_route_table.perimeter.id
}
resource "azurerm_network_security_group" "perimeter" {
  name                = "${local.s.name}-perimeter"
  resource_group_name = local.s.resource_group
  location            = local.s.region
  tags                = local.tags
  security_rule {
    name                       = "SAP-support-SNC"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3299"
    source_address_prefixes    = concat(local.s.vendor_networks, [local.s.firewall_private_ip])
    destination_address_prefix = local.s.router_ip
  }
  security_rule {
    name                       = "deny-inbound"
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
resource "azurerm_subnet_network_security_group_association" "perimeter" {
  subnet_id                 = azurerm_subnet.perimeter.id
  network_security_group_id = azurerm_network_security_group.perimeter.id
}
resource "azurerm_network_interface" "sap" {
  for_each            = local.nodes
  name                = "${local.s.name}-${each.key}"
  resource_group_name = local.s.resource_group
  location            = local.s.region
  tags                = local.tags
  ip_configuration {
    name                          = "private"
    subnet_id                     = each.value.role == "dispatcher" ? local.s.production_subnet_id : azurerm_subnet.perimeter.id
    private_ip_address            = each.value.ip
    private_ip_address_allocation = "Static"
  }
}
resource "azurerm_linux_virtual_machine" "sap" {
  for_each                        = local.nodes
  name                            = "${local.s.name}-${each.key}"
  resource_group_name             = local.s.resource_group
  location                        = local.s.region
  size                            = local.s.size
  zone                            = each.value.zone
  admin_username                  = "sapadmin"
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.sap[each.key].id]
  source_image_id                 = local.s.gallery_image_ids[each.value.role]
  admin_ssh_key {
    username   = "sapadmin"
    public_key = var.ssh_public_key
  }
  identity { type = "SystemAssigned" }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  boot_diagnostics {}
  tags       = local.tags
  depends_on = [azurerm_subnet_network_security_group_association.perimeter, azurerm_subnet_route_table_association.perimeter]
}
resource "azurerm_monitor_diagnostic_setting" "vm" {
  for_each                   = local.nodes
  name                       = "sap-vm-metrics"
  target_resource_id         = azurerm_linux_virtual_machine.sap[each.key].id
  log_analytics_workspace_id = local.s.workspace_id
  enabled_metric { category = "AllMetrics" }
}
output "perimeter_vnet_id" { value = azurerm_virtual_network.perimeter.id }
