###############################################################################
# VNet + Subnet (delegated to NetApp Files)
###############################################################################
resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = [var.address_space]
  tags                = local.tags
}

resource "azurerm_subnet" "netapp" {
  name                 = local.subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.netapp_subnet_prefix]

  delegation {
    name = "netapp-delegation"
    service_delegation {
      name = "Microsoft.Netapp/volumes"
      actions = [
        "Microsoft.Network/networkinterfaces/*",
        "Microsoft.Network/virtualNetworks/subnets/join/action",
      ]
    }
  }
}

###############################################################################
# Azure NetApp Files Account
###############################################################################
module "netapp_main" {
  source  = "Azure/avm-res-netapp-netappaccount/azurerm"
  version = "0.4.0"

  name                = local.netapp_account_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
}

###############################################################################
# Capacity Pool
###############################################################################
resource "azurerm_netapp_pool" "main" {
  name                = local.pool_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.netapp_main.name
  service_level       = var.service_level
  # Pool size must be in TiB — expressed as GiB (1 TiB = 1024 GiB)
  size_in_tb = var.pool_size_tib
  tags       = local.tags
}

###############################################################################
# Volume
###############################################################################
resource "azurerm_netapp_volume" "main" {
  name                = local.volume_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.netapp_main.name
  pool_name           = azurerm_netapp_pool.main.name
  volume_path         = local.volume_name
  service_level       = var.service_level
  subnet_id           = azurerm_subnet.netapp.id
  protocols           = ["NFSv3"]
  storage_quota_in_gb = var.volume_size_gb
  tags                = local.tags

  dynamic "export_policy_rule" {
    for_each = var.producer_export[*]
    content {
      rule_index          = 1
      allowed_clients     = [export_policy_rule.value.client_cidr]
      protocols_enabled   = ["NFSv3"]
      unix_read_write     = true
      root_access_enabled = export_policy_rule.value.bootstrap_root
    }
  }
  lifecycle {
    precondition {
      condition     = var.object_bucket == null || try(!var.producer_export.bootstrap_root, false)
      error_message = "Object publication requires a restricted producer_export with bootstrap_root disabled."
    }
  }
}
