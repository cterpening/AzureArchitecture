# Event Hubs Namespace
module "namespace_main" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = local.eventhub_namespace_name
  location                      = azurerm_resource_group.main.location
  tags                          = local.common_tags
  resource_group_name           = azurerm_resource_group.main.name
  public_network_access_enabled = true
  local_authentication_enabled  = true
  sku                           = var.eventhub_sku
  capacity                      = var.eventhub_capacity
  auto_inflate_enabled          = var.enable_auto_inflate
  maximum_throughput_units      = var.enable_auto_inflate ? var.maximum_throughput_units : null
  enable_telemetry              = false
}

# Event Hub
resource "azurerm_eventhub" "main" {
  name                = local.eventhub_name
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = var.eventhub_partition_count
  message_retention   = var.eventhub_message_retention
}

# Event Hub Authorization Rule for Function App
resource "azurerm_eventhub_authorization_rule" "function_listen" {
  name                = "function-listen-rule"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  eventhub_name       = azurerm_eventhub.main.name
  resource_group_name = azurerm_resource_group.main.name
  listen              = true
  send                = false
  manage              = false
}
