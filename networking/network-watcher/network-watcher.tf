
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

resource "azurerm_network_watcher_flow_log" "main" {
  name                 = local.flow_log_name
  network_watcher_name = azurerm_network_watcher.main.name
  resource_group_name  = azurerm_resource_group.main.name
  target_resource_id   = var.use_existing_nsg_flow_log ? azurerm_network_security_group.main.id : azurerm_virtual_network.main.id
  storage_account_id   = azurerm_storage_account.flow_logs.id
  enabled              = true
  version              = 2
  tags                 = local.tags

  retention_policy {
    enabled = true
    days    = 30
  }

  dynamic "traffic_analytics" {
    for_each = var.enable_monitoring ? [1] : []
    content {
      enabled               = true
      workspace_id          = azurerm_log_analytics_workspace.main[0].workspace_id
      workspace_region      = azurerm_log_analytics_workspace.main[0].location
      workspace_resource_id = azurerm_log_analytics_workspace.main[0].id
      interval_in_minutes   = 10
    }
  }
}
