# Local values for hub-spoke topology
locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  environment        = var.environment
  # Convert spokes list to map for easier iteration
  spokes_by_name = {
    for spoke in var.spokes : spoke.name => spoke
  }

  # Common naming conventions
  naming = {
    hub_nsg_shared_services = "${var.hub_vnet_name}-shared-nsg"
    firewall_pip            = "${var.firewall_name}-pip"
  }

  # Subnet names (Azure-required names)
  subnet_names = {
    gateway  = "GatewaySubnet"
    firewall = "AzureFirewallSubnet"
    bastion  = "AzureBastionSubnet"
  }
}