output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.network.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.network.id
}

output "hub_vnet_id" {
  description = "ID of the hub virtual network"
  value       = azurerm_virtual_network.hub.id
}

output "hub_vnet_name" {
  description = "Name of the hub virtual network"
  value       = azurerm_virtual_network.hub.name
}

output "hub_subnet_ids" {
  description = "Subnet IDs in the hub virtual network"
  value = {
    gateway         = azurerm_subnet.gateway.id
    bastion         = azurerm_subnet.bastion.id
    shared_services = azurerm_subnet.shared_services.id
    firewall        = var.enable_firewall ? azurerm_subnet.firewall[0].id : null
  }
}

output "spoke_vnet_ids" {
  description = "Map of spoke VNet IDs by logical spoke name"
  value = {
    for name, vnet in azurerm_virtual_network.spoke : name => vnet.id
  }
}

output "spoke_vnet_names" {
  description = "Map of spoke VNet names by logical spoke name"
  value = {
    for name, vnet in azurerm_virtual_network.spoke : name => vnet.name
  }
}

output "spoke_subnet_ids" {
  description = "Map of spoke workload subnet IDs by logical spoke name"
  value = {
    for name, subnet in azurerm_subnet.spoke_workload : name => subnet.id
  }
}

output "spoke_route_table_ids" {
  description = "Map of spoke route table IDs when firewall routing is enabled"
  value = var.enable_firewall ? {
    for name, route_table in azurerm_route_table.spoke : name => route_table.id
  } : {}
}

output "hub_to_spoke_peering_ids" {
  description = "Map of hub-to-spoke peering IDs"
  value = {
    for name, peering in azurerm_virtual_network_peering.hub_to_spoke : name => peering.id
  }
}

output "spoke_to_hub_peering_ids" {
  description = "Map of spoke-to-hub peering IDs"
  value = {
    for name, peering in azurerm_virtual_network_peering.spoke_to_hub : name => peering.id
  }
}

output "hub_shared_services_nsg_id" {
  description = "ID of the hub shared services NSG"
  value       = azurerm_network_security_group.hub_shared_services.id
}

output "spoke_nsg_ids" {
  description = "Map of spoke NSG IDs by logical spoke name"
  value = {
    for name, nsg in azurerm_network_security_group.spoke : name => nsg.id
  }
}

output "firewall_id" {
  description = "ID of Azure Firewall if enabled"
  value       = var.enable_firewall ? azurerm_firewall.hub[0].id : null
}

output "firewall_private_ip" {
  description = "Private IP address of Azure Firewall if enabled"
  value       = var.enable_firewall ? azurerm_firewall.hub[0].ip_configuration[0].private_ip_address : null
}

output "firewall_public_ip_address" {
  description = "Public IP address of Azure Firewall if enabled"
  value       = var.enable_firewall ? azurerm_public_ip.firewall[0].ip_address : null
}

output "portal_resource_group_url" {
  description = "Azure Portal URL for the resource group"
  value       = "https://portal.azure.com/#@/resource${azurerm_resource_group.network.id}"
}