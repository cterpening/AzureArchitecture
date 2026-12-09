module "hub" {
  source  = "Azure/avm-res-network-virtualnetwork/azurerm"
  version = "0.23.0"

  name             = var.hub_vnet_name
  location         = azurerm_resource_group.network.location
  parent_id        = azurerm_resource_group.network.id
  address_space    = [var.hub_address_space]
  tags             = var.tags
  enable_telemetry = var.enable_avm_telemetry

  # Match the original AzureRM 3.x starter's subnet outbound-access setting.
  subnets = merge(
    {
      gateway = {
        name                            = "GatewaySubnet"
        address_prefix                  = var.gateway_subnet_prefix
        default_outbound_access_enabled = true
      }
      bastion = {
        name                            = "AzureBastionSubnet"
        address_prefix                  = var.azure_bastion_subnet_prefix
        default_outbound_access_enabled = true
      }
      shared_services = {
        name                            = "shared-services"
        address_prefix                  = var.shared_services_subnet_prefix
        default_outbound_access_enabled = true
        network_security_group          = { id = azurerm_network_security_group.hub_shared_services.id }
      }
    },
    var.enable_firewall ? {
      firewall = {
        name                            = "AzureFirewallSubnet"
        address_prefix                  = var.azure_firewall_subnet_prefix
        default_outbound_access_enabled = true
      }
    } : {}
  )
}

module "spoke" {
  for_each = local.spokes_by_name
  source   = "Azure/avm-res-network-virtualnetwork/azurerm"
  version  = "0.23.0"

  name             = each.value.vnet_name
  location         = azurerm_resource_group.network.location
  parent_id        = azurerm_resource_group.network.id
  address_space    = [each.value.address_space]
  tags             = merge(var.tags, each.value.tags)
  enable_telemetry = var.enable_avm_telemetry

  subnets = {
    workload = {
      name                            = each.value.subnet_name
      address_prefix                  = each.value.subnet_prefix
      default_outbound_access_enabled = true
      network_security_group          = { id = azurerm_network_security_group.spoke[each.key].id }
      route_table                     = var.enable_firewall ? { id = azurerm_route_table.spoke[each.key].id } : null
    }
  }
}
