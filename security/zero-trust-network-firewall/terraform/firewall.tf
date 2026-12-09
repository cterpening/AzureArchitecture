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

resource "azurerm_firewall_policy" "main" {
  name                = local.firewall_policy_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = var.firewall_sku_tier
  tags                = local.common_tags

  dns {
    proxy_enabled = var.enable_dns_proxy
    servers       = []
  }

  # IDPS — only supported on Premium tier
  dynamic "intrusion_detection" {
    for_each = (var.enable_idps && var.firewall_sku_tier == "Premium") ? [1] : []
    content {
      mode = var.idps_mode
    }
  }

  # TLS Inspection — only supported on Premium tier
  dynamic "tls_certificate" {
    for_each = (var.enable_tls_inspection && var.firewall_sku_tier == "Premium") ? [1] : []
    content {
      key_vault_secret_id = azurerm_key_vault_certificate.tls_ca[0].secret_id
      name                = "ZeroTrustCA"
    }
  }
}

# ---------------------------------------------------------------------------
# Firewall Policy Rule Collection Group — baseline zero-trust rules
# ---------------------------------------------------------------------------

resource "azurerm_firewall_policy_rule_collection_group" "baseline" {
  name               = "rcg-baseline"
  firewall_policy_id = azurerm_firewall_policy.main.id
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
  firewall_policy_id  = azurerm_firewall_policy.main.id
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
