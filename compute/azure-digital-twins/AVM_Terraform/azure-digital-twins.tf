# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_digital_twins_instance" "main" {
  name                = "adt-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

module "namespace_main" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = "evhns-adt-${var.environment}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  sku                           = "Standard"
  tags                          = local.tags
  local_authentication_enabled  = true
  public_network_access_enabled = true
  capacity                      = 1
  enable_telemetry              = var.enable_avm_telemetry
}

resource "azurerm_eventhub" "main" {
  name                = "evh-adt-events"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 2
  message_retention   = 1
}
