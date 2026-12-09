variable "split_dns" {
  description = "Optional public Front Door CNAME and matching private Application Gateway address. The public zone must already exist in this subscription."
  type = object({
    public_zone_name           = string
    public_zone_resource_group = string
    record_label               = string
    front_door_hostname        = string
    gateway_private_ipv4       = string
  })
  default = null
  validation {
    condition = var.split_dns == null ? true : (
      var.split_dns.public_zone_resource_group != "" &&
      length(var.split_dns.public_zone_name) <= 253 &&
      length(split(".", var.split_dns.public_zone_name)) >= 2 &&
      alltrue([for label in concat(split(".", var.split_dns.public_zone_name), [var.split_dns.record_label]) :
      can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", label))]) &&
      length("${var.split_dns.record_label}.${var.split_dns.public_zone_name}") <= 253 &&
      can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.([a-z0-9-]+\\.)?azurefd\\.net$", var.split_dns.front_door_hostname)) &&
      can(cidrnetmask("${var.split_dns.gateway_private_ipv4}/32")) &&
      can(regex("^(10\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|192\\.168\\.)", var.split_dns.gateway_private_ipv4))
    )
    error_message = "Supply an existing public zone, one DNS label, a commercial Azure Front Door hostname and a private RFC 1918 gateway IPv4 address."
  }
}

locals {
  split_dns = var.split_dns == null ? {} : { app = var.split_dns }
}

resource "azurerm_dns_cname_record" "public_app" {
  for_each            = local.split_dns
  name                = each.value.record_label
  zone_name           = each.value.public_zone_name
  resource_group_name = each.value.public_zone_resource_group
  ttl                 = 300
  record              = each.value.front_door_hostname
  tags                = local.common_tags
}

resource "azurerm_private_dns_zone" "private_app" {
  for_each            = local.split_dns
  name                = "${each.value.record_label}.${each.value.public_zone_name}"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

resource "azurerm_private_dns_a_record" "private_app" {
  for_each            = local.split_dns
  name                = "@"
  zone_name           = azurerm_private_dns_zone.private_app[each.key].name
  resource_group_name = azurerm_resource_group.main.name
  ttl                 = 300
  records             = [each.value.gateway_private_ipv4]
  tags                = local.common_tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "resolver" {
  for_each              = local.split_dns
  name                  = "resolver-hub"
  private_dns_zone_name = azurerm_private_dns_zone.private_app[each.key].name
  resource_group_name   = azurerm_resource_group.main.name
  virtual_network_id    = azurerm_virtual_network.main.id
  registration_enabled  = false
  tags                  = local.common_tags
}
