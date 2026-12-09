# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "topic_main" {
  source  = "Azure/avm-res-eventgrid-topic/azurerm"
  version = "0.2.0"

  name                  = "egt-${var.environment}"
  location              = azurerm_resource_group.main.location
  tags                  = local.tags
  parent_id             = azurerm_resource_group.main.id
  public_network_access = "Enabled"
  disable_local_auth    = !(true)
  enable_telemetry      = false
}

data "azurerm_eventgrid_topic" "main_export" {
  name                = module.topic_main.topic_name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_storage_account" "main" {
  name                     = "stevtgrid${var.environment}${substr(md5(var.environment), 0, 6)}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_queue" "main" {
  name               = "eventgrid-queue"
  storage_account_id = azurerm_storage_account.main.id
}

resource "azurerm_eventgrid_event_subscription" "main" {
  name  = "sub-storage-queue"
  scope = module.topic_main.resource_id

  storage_queue_endpoint {
    storage_account_id = azurerm_storage_account.main.id
    queue_name         = azurerm_storage_queue.main.name
  }
}
