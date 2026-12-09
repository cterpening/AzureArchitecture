# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_api_management" "main" {
  name                = "apim-${var.workload}-${var.environment}"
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

module "topic_main" {
  source  = "Azure/avm-res-eventgrid-topic/azurerm"
  version = "0.2.0"

  name                  = "egt-${var.workload}-${var.environment}"
  location              = azurerm_resource_group.main.location
  tags                  = local.tags
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  public_network_access = "Enabled"
  disable_local_auth    = !(true)
  enable_telemetry      = false
}

# Only slot names become resource addresses. The provider receives the sensitive URL.
resource "azurerm_eventgrid_event_subscription" "webhook" {
  for_each = nonsensitive(toset(keys(var.webhook_urls)))
  name     = "sub-${each.key}-${var.environment}"
  scope    = module.topic_main.resource_id

  webhook_endpoint {
    url = var.webhook_urls[each.key]
  }
}

moved {
  from = azurerm_eventgrid_event_subscription.sub1
  to   = azurerm_eventgrid_event_subscription.webhook["handler-1"]
}

moved {
  from = azurerm_eventgrid_event_subscription.sub2
  to   = azurerm_eventgrid_event_subscription.webhook["handler-2"]
}
