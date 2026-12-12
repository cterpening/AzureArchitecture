variable "internet_edge" {
  description = "Optional SAP edge paths for two private Web Dispatchers, SAProuter and Cloud Connector."
  type = object({
    gateway_subnet = string, dispatcher_ips = list(string), router_ip = string, connector_ip = string,
    sap_app_ips    = list(string), perimeter_cidr = string, firewall_ip = string
  })
  default = null
  validation {
    condition = var.internet_edge == null || try(
      length(distinct(var.internet_edge.dispatcher_ips)) >= 2 && var.internet_edge.router_ip != var.internet_edge.connector_ip &&
      length(var.internet_edge.sap_app_ips) > 0 && tonumber(split("/", var.internet_edge.gateway_subnet)[1]) > 0 &&
    tonumber(split("/", var.internet_edge.perimeter_cidr)[1]) > 0, false)
    error_message = "Scope the gateway, perimeter and named destination addresses to this SAP system."
  }
}
resource "azurerm_route_table" "internet_edge" {
  count               = var.internet_edge == null ? 0 : 1
  name                = "rt-sap-perimeter-${local.sap_sid_lower}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
  route {
    name                   = "perimeter-via-firewall"
    address_prefix         = var.internet_edge.perimeter_cidr
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = var.internet_edge.firewall_ip
  }
}
resource "azurerm_subnet_route_table_association" "internet_edge" {
  count          = var.internet_edge == null ? 0 : 1
  subnet_id      = azurerm_subnet.app.id
  route_table_id = azurerm_route_table.internet_edge[0].id
}
locals {
  sap_edge_rules = var.internet_edge == null ? {} : {
    "web-dispatcher-tls"       = { priority = 200, source = var.internet_edge.gateway_subnet, targets = var.internet_edge.dispatcher_ips, port = "443" }
    "support-to-application"   = { priority = 210, source = var.internet_edge.router_ip, targets = var.internet_edge.sap_app_ips, port = "3200" }
    "connector-to-application" = { priority = 220, source = var.internet_edge.connector_ip, targets = var.internet_edge.sap_app_ips, port = "44300" }
  }
}
