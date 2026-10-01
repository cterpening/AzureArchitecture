# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_api_management" "main" {
  name                = "apim-${var.workload}-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  publisher_name      = "Platform Team"
  publisher_email     = "platform@example.com"
  sku_name            = "Developer_1"
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventgrid_topic" "main" {
  name                = "egt-${var.workload}-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventgrid_event_subscription" "sub1" {
  name  = "sub-handler-1-${local.environment}"
  scope = azurerm_eventgrid_topic.main.id

  webhook_endpoint {
    url = "https://handler1.example.com/api/events"
  }
}

resource "azurerm_eventgrid_event_subscription" "sub2" {
  name  = "sub-handler-2-${local.environment}"
  scope = azurerm_eventgrid_topic.main.id

  webhook_endpoint {
    url = "https://handler2.example.com/api/events"
  }
}