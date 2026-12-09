locals {
  location = var.location
  # Naming convention
  resource_suffix = "${var.project_name}-${var.environment}-${var.location}"

  flow_log_name_candidate = "stflowlogs${replace(local.resource_suffix, "-", "")}"
  flow_log_storage_name   = length(local.flow_log_name_candidate) <= 24 ? local.flow_log_name_candidate : "stflow${substr(sha256(local.resource_suffix), 0, 18)}"

  # Common tags
  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Networking"
      DataClassification = "Internal"
      Solution           = "Secure Hybrid Network"
    },
    var.tags
  )

  # Subnet configurations
  subnets = {
    gateway = {
      name             = "GatewaySubnet" # Must be exactly "GatewaySubnet"
      address_prefixes = [var.gateway_subnet_prefix]
    }
    firewall = {
      name             = "AzureFirewallSubnet" # Must be exactly "AzureFirewallSubnet"
      address_prefixes = [var.firewall_subnet_prefix]
    }
    dmz = {
      name             = "dmz-subnet"
      address_prefixes = [var.dmz_subnet_prefix]
    }
    internal = {
      name             = "internal-subnet"
      address_prefixes = [var.internal_subnet_prefix]
    }
    bastion = {
      name             = "AzureBastionSubnet" # Must be exactly "AzureBastionSubnet"
      address_prefixes = [var.bastion_subnet_prefix]
    }
  }

  # VPN Gateway configuration
  vpn_gateway_name = "vpngw-${local.resource_suffix}"
  vpn_pip_name     = "pip-vpngw-${local.resource_suffix}"

  # Azure Firewall configuration
  firewall_name     = "afw-${local.resource_suffix}"
  firewall_pip_name = "pip-afw-${local.resource_suffix}"

  # Bastion configuration
  bastion_name     = "bas-${local.resource_suffix}"
  bastion_pip_name = "pip-bas-${local.resource_suffix}"

  # Log Analytics configuration
  log_analytics_name = "log-${local.resource_suffix}"

  # Network Watcher configuration
  network_watcher_name = "nw-${local.resource_suffix}"
}
