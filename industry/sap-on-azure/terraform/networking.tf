resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = [var.vnet_address_space]
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Subnets
# ---------------------------------------------------------------------------

resource "azurerm_subnet" "app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_app_prefix]
}

resource "azurerm_subnet" "db" {
  name                 = "snet-db"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_db_prefix]
}

resource "azurerm_subnet" "mgmt" {
  name                 = "snet-mgmt"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_mgmt_prefix]
}

resource "azurerm_subnet" "anf" {
  name                 = "snet-anf"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_anf_prefix]

  delegation {
    name = "anf-delegation"
    service_delegation {
      name    = "Microsoft.Netapp/volumes"
      actions = ["Microsoft.Network/networkinterfaces/*", "Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

resource "azurerm_subnet" "bastion" {
  count = var.enable_bastion ? 1 : 0

  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_bastion_prefix]
}

# ---------------------------------------------------------------------------
# Network Security Groups
# ---------------------------------------------------------------------------

resource "azurerm_network_security_group" "app" {
  dynamic "security_rule" {
    for_each = var.sap_application[*]
    content {
      name                         = "private-web-dispatchers"
      priority                     = 180
      direction                    = "Inbound"
      access                       = "Allow"
      protocol                     = "Tcp"
      source_port_range            = "*"
      destination_port_range       = "443"
      source_address_prefixes      = security_rule.value.client_prefixes
      destination_address_prefixes = security_rule.value.dispatcher_ips
    }
  }
  dynamic "security_rule" {
    for_each = var.sap_application[*]
    content {
      name                       = "sap-enqueue-replication"
      priority                   = 190
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = [format("39%02d", var.sap_ascs_instance_num), format("39%02d", local.ers_instance)]
      source_address_prefix      = var.subnet_app_prefix
      destination_address_prefix = var.subnet_app_prefix
    }
  }
  dynamic "security_rule" {
    for_each = local.sap_edge_rules
    content {
      name                         = security_rule.key
      priority                     = security_rule.value.priority
      direction                    = "Inbound"
      access                       = "Allow"
      protocol                     = "Tcp"
      source_port_range            = "*"
      destination_port_range       = security_rule.value.port
      source_address_prefix        = security_rule.value.source
      destination_address_prefixes = security_rule.value.targets
    }
  }
  name                = "nsg-app-${local.sap_sid_lower}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  security_rule {
    name                       = "allow-ssh-from-mgmt"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.subnet_mgmt_prefix
    destination_address_prefix = var.subnet_app_prefix
  }

  security_rule {
    name                       = "allow-sap-from-app"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["3200-3299", "3600-3699", "4300-4399", "8000-8099"]
    source_address_prefix      = var.subnet_app_prefix
    destination_address_prefix = var.subnet_app_prefix
  }

  security_rule {
    name                       = "deny-all-inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  dynamic "security_rule" {
    for_each = var.landscape_networking || local.application_ha ? [1] : []
    content {
      name                       = "landscape-ascs-probe"
      priority                   = 130
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = local.application_ha ? [tostring(local.ascs_probe_port), tostring(local.ers_probe), "443"] : [tostring(local.ascs_probe_port)]
      source_address_prefix      = "AzureLoadBalancer"
      destination_address_prefix = var.subnet_app_prefix
    }
  }

  dynamic "security_rule" {
    for_each = var.landscape_networking || local.application_ha ? [1] : []
    content {
      name                       = "landscape-ascs-cluster"
      priority                   = 140
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Udp"
      source_port_range          = "*"
      destination_port_ranges    = ["5405"]
      source_address_prefix      = var.subnet_app_prefix
      destination_address_prefix = var.subnet_app_prefix
    }
  }
}

resource "azurerm_network_security_group" "db" {
  name                = "nsg-db-${local.sap_sid_lower}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  security_rule {
    name                       = "allow-ssh-from-mgmt"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.subnet_mgmt_prefix
    destination_address_prefix = var.subnet_db_prefix
  }

  security_rule {
    name                       = "allow-hana-from-app"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["30013-30015", "30040-30044", "1128", "1129"]
    source_address_prefix      = var.subnet_app_prefix
    destination_address_prefix = var.subnet_db_prefix
  }

  security_rule {
    name                       = "allow-hana-replication"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["40000-40099"]
    source_address_prefix      = var.subnet_db_prefix
    destination_address_prefix = var.subnet_db_prefix
  }

  security_rule {
    name                       = "deny-all-inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  dynamic "security_rule" {
    for_each = var.landscape_networking || local.hana_protected ? [1] : []
    content {
      name                       = "landscape-hana-probe"
      priority                   = 130
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = [tostring(local.hana_probe_port)]
      source_address_prefix      = "AzureLoadBalancer"
      destination_address_prefix = var.subnet_db_prefix
    }
  }

  dynamic "security_rule" {
    for_each = var.landscape_networking || local.hana_protected ? [1] : []
    content {
      name                       = "landscape-hana-cluster"
      priority                   = 140
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Udp"
      source_port_range          = "*"
      destination_port_ranges    = ["5405"]
      source_address_prefix      = var.subnet_db_prefix
      destination_address_prefix = var.subnet_db_prefix
    }
  }

  dynamic "security_rule" {
    for_each = var.landscape_networking && var.replication_peer_prefix != null ? [1] : []
    content {
      name                       = "landscape-hana-dr"
      priority                   = 150
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = ["40000-40099"]
      source_address_prefix      = var.replication_peer_prefix
      destination_address_prefix = var.subnet_db_prefix
    }
  }
}

resource "azurerm_network_security_group" "mgmt" {
  name                = "nsg-mgmt-${local.sap_sid_lower}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  security_rule {
    name                       = "deny-all-inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# ---------------------------------------------------------------------------
# NSG Associations
# ---------------------------------------------------------------------------

resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}

resource "azurerm_subnet_network_security_group_association" "db" {
  subnet_id                 = azurerm_subnet.db.id
  network_security_group_id = azurerm_network_security_group.db.id
}

resource "azurerm_subnet_network_security_group_association" "mgmt" {
  subnet_id                 = azurerm_subnet.mgmt.id
  network_security_group_id = azurerm_network_security_group.mgmt.id
}

# ---------------------------------------------------------------------------
# Azure Bastion (optional)
# ---------------------------------------------------------------------------

resource "azurerm_public_ip" "bastion" {
  count = var.enable_bastion ? 1 : 0

  name                = "pip-bastion-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_bastion_host" "main" {
  count = var.enable_bastion ? 1 : 0

  name                = "bas-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  ip_configuration {
    name                 = "ipconfig"
    subnet_id            = azurerm_subnet.bastion[0].id
    public_ip_address_id = azurerm_public_ip.bastion[0].id
  }
}
