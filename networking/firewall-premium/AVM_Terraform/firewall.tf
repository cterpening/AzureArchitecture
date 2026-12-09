
resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "fw" {
  name                 = local.fw_subnet
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/26"]
}

resource "azurerm_subnet" "fw_mgmt" {
  name                 = local.fw_mgmt_subnet
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/26"]
}

resource "azurerm_public_ip" "fw" {
  name                = local.pip_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_public_ip" "fw_mgmt" {
  name                = local.pip_mgmt_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_firewall_policy" "main" {
  name                = local.fw_policy_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Premium"
  tags                = local.tags

  intrusion_detection {
    mode = "Alert"
  }
}

module "firewall_main" {
  source  = "Azure/avm-res-network-azurefirewall/azurerm"
  version = "0.5.0"

  name                = local.fw_name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  firewall_sku_name   = "AZFW_VNet"
  firewall_sku_tier   = "Premium"
  ip_configurations = {
    ip0 = {
      name                 = "primary"
      subnet_id            = azurerm_subnet.fw.id
      public_ip_address_id = azurerm_public_ip.fw.id
    }
  }
  firewall_management_ip_configuration = {
    name                 = "management"
    subnet_id            = azurerm_subnet.fw_mgmt.id
    public_ip_address_id = azurerm_public_ip.fw_mgmt.id
  }
  firewall_policy_id = azurerm_firewall_policy.main.id
  enable_telemetry   = false
}

resource "azurerm_monitor_diagnostic_setting" "fw" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-${local.fw_name}"
  target_resource_id         = module.firewall_main.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "AzureFirewallApplicationRule"
  }
  enabled_log {
    category = "AzureFirewallNetworkRule"
  }
  enabled_log {
    category = "AzureFirewallThreatIntel"
  }
  enabled_log {
    category = "AzureFirewallIDSSignature"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
