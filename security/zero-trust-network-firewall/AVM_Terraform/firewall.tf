# ---------------------------------------------------------------------------
# Public IPs for Firewall
# ---------------------------------------------------------------------------

resource "azurerm_public_ip" "firewall" {
  name                = local.firewall_pip_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.firewall_availability_zones
  tags                = local.common_tags
}

resource "azurerm_public_ip" "firewall_mgmt" {
  name                = local.firewall_mgmt_pip_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.firewall_availability_zones
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Azure Firewall Policy
# ---------------------------------------------------------------------------

module "firewallpolicy_main" {
  source  = "Azure/avm-res-network-firewallpolicy/azurerm"
  version = "0.4.0"

  name                                = local.firewall_policy_name
  tags                                = local.common_tags
  enable_telemetry                    = var.enable_avm_telemetry
  location                            = azurerm_resource_group.main.location
  parent_id                           = azurerm_resource_group.main.id
  firewall_policy_sku                 = var.firewall_sku_tier
  firewall_policy_dns                 = { proxy_enabled = var.enable_dns_proxy, servers = [] }
  firewall_policy_intrusion_detection = var.enable_idps && var.firewall_sku_tier == "Premium" ? { mode = var.idps_mode } : null
  firewall_policy_tls_certificate     = var.enable_tls_inspection && var.firewall_sku_tier == "Premium" ? { key_vault_secret_id = azurerm_key_vault_certificate.tls_ca[0].secret_id, name = "ZeroTrustCA" } : null
}

# ---------------------------------------------------------------------------
# Firewall Policy Rule Collection Group — baseline zero-trust rules
# ---------------------------------------------------------------------------

resource "azurerm_firewall_policy_rule_collection_group" "baseline" {
  name               = "rcg-baseline"
  firewall_policy_id = module.firewallpolicy_main.resource_id
  priority           = 100

  # Application rules — FQDN-based filtering
  application_rule_collection {
    name     = "arc-allow-windows-update"
    priority = 200
    action   = "Allow"

    rule {
      name             = "AllowWindowsUpdate"
      source_addresses = [var.workload_subnet_prefix, var.management_subnet_prefix]
      destination_fqdns = [
        "*.windowsupdate.microsoft.com",
        "*.update.microsoft.com",
        "*.windowsupdate.com",
        "*.microsoft.com",
        "*.msftconnecttest.com",
        "*.msocsp.com",
        "ocsp.msocsp.com",
        "*.digicert.com",
        "*.verisign.com",
      ]
      protocols {
        port = "443"
        type = "Https"
      }
      protocols {
        port = "80"
        type = "Http"
      }
    }
  }

  application_rule_collection {
    name     = "arc-allow-azure-monitor"
    priority = 210
    action   = "Allow"

    rule {
      name             = "AllowAzureMonitor"
      source_addresses = [var.workload_subnet_prefix, var.management_subnet_prefix]
      destination_fqdns = [
        "*.ods.opinsights.azure.com",
        "*.oms.opinsights.azure.com",
        "*.blob.core.windows.net",
        "*.azure-automation.net",
      ]
      protocols {
        port = "443"
        type = "Https"
      }
    }
  }

  # Network rules — IP/port-based filtering
  network_rule_collection {
    name     = "nrc-allow-dns"
    priority = 100
    action   = "Allow"

    rule {
      name                  = "AllowDNS"
      protocols             = ["UDP", "TCP"]
      source_addresses      = [var.workload_subnet_prefix, var.management_subnet_prefix]
      destination_addresses = ["168.63.129.16", "1.1.1.1"]
      destination_ports     = ["53"]
    }
  }

  network_rule_collection {
    name     = "nrc-allow-ntp"
    priority = 110
    action   = "Allow"

    rule {
      name              = "AllowNTP"
      protocols         = ["UDP"]
      source_addresses  = [var.workload_subnet_prefix, var.management_subnet_prefix]
      destination_fqdns = ["time.windows.com"]
      destination_ports = ["123"]
    }
  }

  # NAT rules — inbound DNAT example (disabled by default; shows pattern)
  # Add DNAT rules here for inbound traffic if required
}

# ---------------------------------------------------------------------------
# Azure Firewall
# ---------------------------------------------------------------------------

resource "azurerm_firewall" "main" {
  name                = local.firewall_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "AZFW_VNet"
  sku_tier            = var.firewall_sku_tier
  zones               = var.firewall_availability_zones
  firewall_policy_id  = module.firewallpolicy_main.resource_id
  tags                = local.common_tags

  ip_configuration {
    name                 = "fw-ipconfig"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }

  management_ip_configuration {
    name                 = "fw-mgmt-ipconfig"
    subnet_id            = azurerm_subnet.firewall_mgmt.id
    public_ip_address_id = azurerm_public_ip.firewall_mgmt.id
  }
}
