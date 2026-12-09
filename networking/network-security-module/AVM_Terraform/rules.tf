locals {
  rules = {
    web = {
      AllowHTTPSInbound = {
        priority    = 100
        direction   = "Inbound"
        access      = var.allow_internet_to_web ? "Allow" : "Deny"
        protocol    = "Tcp"
        source      = "Internet"
        destination = var.subnet_prefixes.web
        port        = "443"
      }
      AllowHTTPInbound = {
        priority    = 110
        direction   = "Inbound"
        access      = var.allow_internet_to_web ? "Allow" : "Deny"
        protocol    = "Tcp"
        source      = "Internet"
        destination = var.subnet_prefixes.web
        port        = "80"
      }
      DenyRDPInbound = {
        priority    = 500
        direction   = "Inbound"
        access      = "Deny"
        protocol    = "Tcp"
        source      = "Internet"
        destination = "*"
        port        = "3389"
      }
      DenySSHInbound = {
        priority    = 510
        direction   = "Inbound"
        access      = "Deny"
        protocol    = "Tcp"
        source      = "Internet"
        destination = "*"
        port        = "22"
      }
      AllowToAppTier = {
        priority    = 200
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.web
        destination = var.subnet_prefixes.app
        port        = "*"
      }
      AllowToKeyVault = {
        priority    = 210
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.web
        destination = "AzureCloud"
        port        = "443"
      }
      AllowToAzureMonitor = {
        priority    = 220
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.web
        destination = "AzureMonitor"
        port        = "443"
      }
      DenyInternetOutbound = {
        priority    = 1000
        direction   = "Outbound"
        access      = "Deny"
        protocol    = "*"
        source      = var.subnet_prefixes.web
        destination = "Internet"
        port        = "*"
      }
    }
    app = {
      AllowFromWebTier = {
        priority    = 100
        direction   = "Inbound"
        access      = "Allow"
        protocol    = "*"
        source      = var.subnet_prefixes.web
        destination = var.subnet_prefixes.app
        port        = "*"
      }
      AllowFromManagement = {
        priority    = 110
        direction   = "Inbound"
        access      = "Allow"
        protocol    = "*"
        source      = var.subnet_prefixes.management
        destination = var.subnet_prefixes.app
        port        = "*"
      }
      DenyAllInbound = {
        priority    = 1000
        direction   = "Inbound"
        access      = "Deny"
        protocol    = "*"
        source      = "*"
        destination = "*"
        port        = "*"
      }
      AllowToDataTier = {
        priority    = 200
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.app
        destination = var.subnet_prefixes.data
        port        = "1433"
      }
      AllowToKeyVault = {
        priority    = 210
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.app
        destination = "AzureCloud"
        port        = "443"
      }
      AllowToStorage = {
        priority    = 220
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.app
        destination = "Storage"
        port        = "443"
      }
      AllowToAzureMonitor = {
        priority    = 230
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.app
        destination = "AzureMonitor"
        port        = "443"
      }
    }
    data = {
      AllowSQLFromAppTier = {
        priority    = 100
        direction   = "Inbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.app
        destination = var.subnet_prefixes.data
        port        = "1433"
      }
      AllowCosmosFromAppTier = {
        priority    = 110
        direction   = "Inbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.app
        destination = var.subnet_prefixes.data
        port        = "443"
      }
      DenyAllInbound = {
        priority    = 1000
        direction   = "Inbound"
        access      = "Deny"
        protocol    = "*"
        source      = "*"
        destination = "*"
        port        = "*"
      }
      AllowToAzureMonitor = {
        priority    = 200
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.data
        destination = "AzureMonitor"
        port        = "443"
      }
    }
    management = {
      AllowRDPFromSpecificIP = {
        priority    = 100
        direction   = "Inbound"
        access      = var.management_source_ip == null ? "Deny" : "Allow"
        protocol    = "Tcp"
        source      = coalesce(var.management_source_ip, "255.255.255.255/32")
        destination = var.subnet_prefixes.management
        port        = "3389"
      }
      DenyAllInbound = {
        priority    = 1000
        direction   = "Inbound"
        access      = "Deny"
        protocol    = "*"
        source      = "*"
        destination = "*"
        port        = "*"
      }
      AllowToAzureServices = {
        priority    = 200
        direction   = "Outbound"
        access      = "Allow"
        protocol    = "Tcp"
        source      = var.subnet_prefixes.management
        destination = "AzureCloud"
        port        = "443"
      }
    }
  }
}
