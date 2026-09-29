resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_iothub" "main" {
  name                = local.iothub_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags

  sku {
    name     = "S1"
    capacity = 1
  }
}

resource "azurerm_iothub_dps" "main" {
  name                = local.dps_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_policy   = "Hashed"
  tags                = local.tags

  sku {
    name     = "S1"
    capacity = 1
  }

  linked_hub {
    connection_string       = "HostName=${azurerm_iothub.main.hostname};SharedAccessKeyName=iothubowner;SharedAccessKey=${azurerm_iothub.main.shared_access_policy[0].primary_key}"
    location                = azurerm_resource_group.main.location
    apply_allocation_policy = true
  }
}
