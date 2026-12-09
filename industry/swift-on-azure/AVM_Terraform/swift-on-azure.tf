# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "swift" {
  name                = "vnet-swift-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.swift_vnet_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "messaging" {
  name                 = "snet-swift-messaging-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.swift.name
  address_prefixes     = [var.messaging_subnet_cidr]
}

resource "azurerm_subnet" "hsm" {
  name                 = "snet-swift-hsm-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.swift.name
  address_prefixes     = [var.hsm_subnet_cidr]
}

resource "azurerm_network_security_group" "swift" {
  name                = "nsg-swift-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  security_rule {
    name                       = "AllowSwiftGpi"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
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

resource "azurerm_subnet_network_security_group_association" "messaging" {
  subnet_id                 = azurerm_subnet.messaging.id
  network_security_group_id = azurerm_network_security_group.swift.id
}

resource "azurerm_dedicated_hardware_security_module" "main" {
  name                = "hsm-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "payShield10K_LMK1_CPS60"
  tags                = local.common_tags

  network_profile {
    network_interface_private_ip_addresses = [var.hsm_private_ip]
    subnet_id                              = azurerm_subnet.hsm.id
  }

  management_network_profile {
    network_interface_private_ip_addresses = [var.hsm_management_ip]
    subnet_id                              = azurerm_subnet.hsm.id
  }
}

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "premium"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

module "bus_main" {
  source  = "Azure/avm-res-servicebus-namespace/azurerm"
  version = "0.5.0"

  name                          = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  tags                          = local.common_tags
  enable_telemetry              = var.enable_avm_telemetry
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  sku                           = "Premium"
  capacity                      = 1
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
}

resource "azurerm_servicebus_queue" "inbound" {
  name         = "swift-inbound"
  namespace_id = module.bus_main.resource_id

  requires_duplicate_detection = true
  lock_duration                = "PT5M"
  max_delivery_count           = 3
}

resource "azurerm_servicebus_queue" "outbound" {
  name         = "swift-outbound"
  namespace_id = module.bus_main.resource_id

  requires_duplicate_detection = true
  lock_duration                = "PT5M"
  max_delivery_count           = 3
}
