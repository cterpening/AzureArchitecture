variable "financial_services" {
  type = object({
    hub_vnet_id               = string
    firewall_private_ip       = string
    cluster_principal_id      = string
    aro_provider_principal_id = string
  })
  default     = null
  description = "New private FIPS-validated cluster with a peered firewall hub and user-defined egress."
  validation {
    condition = var.financial_services == null ? true : (
      can(regex("(?i)^/subscriptions/[0-9a-f-]+/resourceGroups/[^/]+/providers/Microsoft.Network/virtualNetworks/[^/]+$", var.financial_services.hub_vnet_id)) &&
      can(cidrnetmask("${var.financial_services.firewall_private_ip}/32")) &&
    var.financial_services.cluster_principal_id != var.financial_services.aro_provider_principal_id)
    error_message = "Supply the existing firewall hub VNet, IPv4 next hop, and the distinct ARO cluster and resource-provider principal object IDs."
  }
}
resource "azurerm_route_table" "finance" {
  count               = var.financial_services == null ? 0 : 1
  name                = "rt-${var.workload}-${var.environment}-egress"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
  route {
    name                   = "default-to-hub-firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = var.financial_services.firewall_private_ip
  }
}
resource "azurerm_subnet_route_table_association" "finance" {
  for_each       = var.financial_services == null ? {} : { master = azurerm_subnet.master.id, worker = azurerm_subnet.worker.id }
  subnet_id      = each.value
  route_table_id = azurerm_route_table.finance[0].id
}
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  count                     = var.financial_services == null ? 0 : 1
  name                      = "to-platform"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.main.name
  remote_virtual_network_id = var.financial_services.hub_vnet_id
  allow_forwarded_traffic   = true
}
resource "azapi_resource" "hub_to_spoke" {
  count     = var.financial_services == null ? 0 : 1
  type      = "Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01"
  name      = "to-${azurerm_virtual_network.main.name}"
  parent_id = var.financial_services.hub_vnet_id
  body = { properties = {
    remoteVirtualNetwork      = { id = azurerm_virtual_network.main.id }
    allowVirtualNetworkAccess = true, allowForwardedTraffic = true
  } }
}
resource "azurerm_role_assignment" "finance_network" {
  for_each = var.financial_services == null ? {} : {
    cluster = var.financial_services.cluster_principal_id, resource_provider = var.financial_services.aro_provider_principal_id
  }
  scope                = azurerm_virtual_network.main.id
  role_definition_name = "Network Contributor"
  principal_id         = each.value
  principal_type       = "ServicePrincipal"
}
