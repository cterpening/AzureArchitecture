# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "namespace_main" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = "evhns-${var.workload}-${var.environment}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  sku                           = "Standard"
  capacity                      = 2
  tags                          = local.tags
  local_authentication_enabled  = true
  public_network_access_enabled = true
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_eventhub" "main" {
  name                = "evh-realtime"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 4
  message_retention   = 1
}

resource "azurerm_storage_account" "main" {
  name                     = "stfabric${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = true
  tags                     = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_data_lake_gen2_filesystem" "main" {
  name               = "onelake"
  storage_account_id = azurerm_storage_account.main.id
}

module "capacity_main" {
  source  = "Azure/avm-res-fabric-capacity/azure"
  version = "0.3.0"

  name                   = local.fabric_name
  parent_id              = azurerm_resource_group.main.id
  location               = local.location
  sku_name               = "F2"
  administration_members = var.capacity_administrators
  tags                   = local.tags
  enable_telemetry       = var.enable_avm_telemetry
}
