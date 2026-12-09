module "zone" {
  for_each = toset(var.private_dns_zones)
  source   = "Azure/avm-res-network-privatednszone/azurerm"
  version  = "0.6.0"

  domain_name      = each.value
  parent_id        = azurerm_resource_group.main.id
  location         = var.location
  tags             = local.tags
  enable_telemetry = false

  virtual_network_links = {
    hub = {
      name                 = "link-hub-${replace(each.value, ".", "-")}"
      virtual_network_id   = azurerm_virtual_network.hub.id
      registration_enabled = false
      tags                 = local.tags
    }
    spoke = {
      name                 = "link-spoke-${replace(each.value, ".", "-")}"
      virtual_network_id   = azurerm_virtual_network.spoke.id
      registration_enabled = false
      tags                 = local.tags
    }
  }
}
