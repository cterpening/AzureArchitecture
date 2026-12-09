
resource "azurerm_storage_account" "flow_logs" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_network_security_group" "main" {
  name                = local.nsg_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

resource "azurerm_network_watcher" "main" {
  name                = local.network_watcher_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

module "watcher_main" {
  location = azurerm_network_watcher.main.location
  source   = "Azure/avm-res-network-networkwatcher/azurerm"
  version  = "0.4.0"

  tags                 = local.tags
  resource_group_name  = azurerm_resource_group.main.name
  network_watcher_name = azurerm_network_watcher.main.name
  network_watcher_id   = azurerm_network_watcher.main.id
  flow_logs = { workload = {
    storage_account_id = azurerm_storage_account.flow_logs.id
    target_resource_id = var.use_existing_nsg_flow_log ? azurerm_network_security_group.main.id : azurerm_virtual_network.main.id
    enabled            = true
    version            = 2
    name               = local.flow_log_name
    retention_policy = {
      enabled = true
      days    = 30
    }
    traffic_analytics = var.enable_monitoring ? {
      enabled               = true
      workspace_id          = azurerm_log_analytics_workspace.main[0].workspace_id
      workspace_region      = azurerm_log_analytics_workspace.main[0].location
      workspace_resource_id = azurerm_log_analytics_workspace.main[0].id
      interval_in_minutes   = 10
    } : null
  } }
  enable_telemetry = false
}
