# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_eventgrid_topic" "main" {
  name                = "egt-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_storage_account" "main" {
  name                            = "stevtgrid${var.environment}${substr(md5(var.environment), 0, 6)}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags
}

resource "azurerm_storage_queue" "main" {
  name               = "eventgrid-queue"
  storage_account_id = azurerm_storage_account.main.id
}

resource "azurerm_eventgrid_event_subscription" "main" {
  name  = "sub-storage-queue"
  scope = azurerm_eventgrid_topic.main.id

  storage_queue_endpoint {
    storage_account_id = azurerm_storage_account.main.id
    queue_name         = azurerm_storage_queue.main.name
  }
}