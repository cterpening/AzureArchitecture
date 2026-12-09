# Public IP for Azure Firewall
resource "azurerm_public_ip" "firewall" {
  name                = local.firewall_pip_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

# Azure Firewall
resource "azurerm_firewall" "main" {
  name                = local.firewall_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "AZFW_VNet"
  sku_tier            = var.firewall_sku_tier
  threat_intel_mode   = var.firewall_threat_intel_mode
  dns_servers         = var.enable_firewall_dns_proxy ? null : []
  tags                = local.common_tags

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }
}

# Firewall Policy
module "policy_main" {
  source  = "Azure/avm-res-network-firewallpolicy/azurerm"
  version = "0.4.0"

  name                                     = "afwp-${local.resource_suffix}"
  location                                 = azurerm_resource_group.main.location
  tags                                     = local.common_tags
  resource_group_name                      = azurerm_resource_group.main.name
  firewall_policy_sku                      = var.firewall_sku_tier
  firewall_policy_threat_intelligence_mode = var.firewall_threat_intel_mode
  firewall_policy_dns = {
    proxy_enabled = var.enable_firewall_dns_proxy
  }
  enable_telemetry = false
}

# Firewall Policy Rule Collection Group
resource "azurerm_firewall_policy_rule_collection_group" "main" {
  name               = "DefaultRuleCollectionGroup"
  firewall_policy_id = module.policy_main.resource_id
  priority           = 100

  # Network Rule Collection - Allow outbound to Internet
  network_rule_collection {
    name     = "AllowInternetOutbound"
    priority = 100
    action   = "Allow"

    rule {
      name                  = "AllowHTTP"
      protocols             = ["TCP"]
      source_addresses      = ["*"]
      destination_addresses = ["*"]
      destination_ports     = ["80"]
    }

    rule {
      name                  = "AllowHTTPS"
      protocols             = ["TCP"]
      source_addresses      = ["*"]
      destination_addresses = ["*"]
      destination_ports     = ["443"]
    }

    rule {
      name                  = "AllowDNS"
      protocols             = ["UDP"]
      source_addresses      = ["*"]
      destination_addresses = ["*"]
      destination_ports     = ["53"]
    }
  }

  # Network Rule Collection - Allow VPN to Internal
  network_rule_collection {
    name     = "AllowVpnToInternal"
    priority = 110
    action   = "Allow"

    rule {
      name                  = "AllowAllVpnToInternal"
      protocols             = ["Any"]
      source_addresses      = var.on_premises_address_space
      destination_addresses = [var.internal_subnet_prefix]
      destination_ports     = ["*"]
    }
  }

  # Application Rule Collection - Allow specific FQDNs
  application_rule_collection {
    name     = "AllowSpecificFQDNs"
    priority = 200
    action   = "Allow"

    rule {
      name = "AllowMicrosoft"

      protocols {
        type = "Https"
        port = 443
      }

      protocols {
        type = "Http"
        port = 80
      }

      source_addresses = ["*"]

      destination_fqdns = [
        "*.microsoft.com",
        "*.windows.net",
        "*.azure.com",
        "*.azure.net"
      ]
    }

    rule {
      name = "AllowWindowsUpdate"

      protocols {
        type = "Https"
        port = 443
      }

      protocols {
        type = "Http"
        port = 80
      }

      source_addresses = ["*"]

      destination_fqdn_tags = [
        "WindowsUpdate"
      ]
    }
  }
}

# Associate Firewall Policy with Firewall
resource "azurerm_firewall_policy_rule_collection_group" "firewall_association" {
  name               = "FirewallPolicyAssociation"
  firewall_policy_id = module.policy_main.resource_id
  priority           = 500

  depends_on = [
    azurerm_firewall.main,
    module.policy_main
  ]
}
