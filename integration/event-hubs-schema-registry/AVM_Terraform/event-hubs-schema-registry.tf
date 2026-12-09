# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

module "namespace_main" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = "evhns-${var.project_name}-${local.resource_suffix}"
  location                      = azurerm_resource_group.main.location
  tags                          = local.common_tags
  resource_group_name           = azurerm_resource_group.main.name
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
  local_authentication_enabled  = true
  sku                           = "Standard"
  capacity                      = 1
  enable_telemetry              = false
}

resource "azurerm_eventhub" "events" {
  name                = "events"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 4
  message_retention   = 1
}

resource "azurerm_eventhub_namespace_schema_group" "avro" {
  name                 = "event-schemas"
  namespace_id         = module.namespace_main.resource_id
  schema_compatibility = "Forward"
  schema_type          = "Avro"
}

resource "azurerm_eventhub_namespace_schema_group" "json" {
  name                 = "json-schemas"
  namespace_id         = module.namespace_main.resource_id
  schema_compatibility = "Backward"
  schema_type          = "Unknown"
}

resource "azurerm_eventhub_consumer_group" "processor" {
  name                = "processor-consumer"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  eventhub_name       = azurerm_eventhub.events.name
  resource_group_name = azurerm_resource_group.main.name
}
