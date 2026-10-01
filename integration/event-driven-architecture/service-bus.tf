# ============================================================================
# Service Bus Resources
# ============================================================================

# Service Bus Namespace
resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${local.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = var.service_bus_sku

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

# Service Bus Topic - Events
resource "azurerm_servicebus_topic" "events" {
  name         = "events"
  namespace_id = azurerm_servicebus_namespace.main.id

  enable_partitioning   = true
  max_size_in_megabytes = var.service_bus_sku == "Premium" ? 81920 : 5120
}

# Service Bus Subscription - Processor
resource "azurerm_servicebus_subscription" "processor" {
  name               = "processor"
  topic_id           = azurerm_servicebus_topic.events.id
  max_delivery_count = 10
}

# Service Bus Topic - Commands
resource "azurerm_servicebus_topic" "commands" {
  name         = "commands"
  namespace_id = azurerm_servicebus_namespace.main.id

  enable_partitioning   = true
  max_size_in_megabytes = var.service_bus_sku == "Premium" ? 81920 : 5120
}

# Service Bus Subscription - Command Handler
resource "azurerm_servicebus_subscription" "command_handler" {
  name               = "command-handler"
  topic_id           = azurerm_servicebus_topic.commands.id
  max_delivery_count = 10
}