variable "hybrid_dns" {
  description = "Optional Azure-hosted private namespace, a representative A record, and the existing workload VNet that uses Azure DNS."
  type = object({
    zone_name        = string
    record_name      = string
    ipv4_address     = string
    workload_vnet_id = string
  })
  default = null
}

locals {
  hybrid_zone = var.hybrid_dns == null ? {} : { hybrid = var.hybrid_dns }
}

resource "azurerm_private_dns_zone" "hybrid" {
  for_each            = local.hybrid_zone
  name                = each.value.zone_name
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

resource "azurerm_private_dns_a_record" "hybrid" {
  for_each            = local.hybrid_zone
  name                = each.value.record_name
  private_dns_zone_id = azurerm_private_dns_zone.hybrid[each.key].id
  ttl                 = 300
  records             = [each.value.ipv4_address]
  tags                = local.common_tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "hybrid_resolver" {
  for_each             = local.hybrid_zone
  name                 = "resolver"
  private_dns_zone_id  = azurerm_private_dns_zone.hybrid[each.key].id
  virtual_network_id   = azurerm_virtual_network.main.id
  registration_enabled = false
  tags                 = local.common_tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "hybrid_workload" {
  for_each             = local.hybrid_zone
  name                 = "workload"
  private_dns_zone_id  = azurerm_private_dns_zone.hybrid[each.key].id
  virtual_network_id   = each.value.workload_vnet_id
  registration_enabled = false
  tags                 = local.common_tags
}

resource "azurerm_private_dns_resolver_virtual_network_link" "workload" {
  for_each                  = local.hybrid_zone
  name                      = "vnetlink-workload"
  dns_forwarding_ruleset_id = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id
  virtual_network_id        = each.value.workload_vnet_id
}
