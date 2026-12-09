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
  source  = "Azure/avm-res-servicebus-namespace/azurerm"
  version = "0.5.0"

  name                         = "sb-${var.project_name}-${local.resource_suffix}"
  location                     = azurerm_resource_group.main.location
  tags                         = local.common_tags
  resource_group_name          = azurerm_resource_group.main.name
  managed_identities           = { system_assigned = true }
  network_rule_config          = { default_action = "Allow", trusted_services_allowed = false }
  sku                          = "Premium"
  capacity                     = 1
  premium_messaging_partitions = 1
  minimum_tls_version          = "1.2"
  local_auth_enabled           = false
  enable_telemetry             = false
}

resource "azurerm_servicebus_queue" "orders" {
  name                                 = "orders"
  namespace_id                         = module.namespace_main.resource_id
  requires_session                     = true
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P7D"
  max_size_in_megabytes                = 1024
  partitioning_enabled                 = false
  lock_duration                        = "PT5M"
}

resource "azurerm_servicebus_queue" "notifications" {
  name                                 = "notifications"
  namespace_id                         = module.namespace_main.resource_id
  requires_session                     = false
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P1D"
  max_size_in_megabytes                = 1024
}

resource "azurerm_servicebus_topic" "events" {
  name                  = "events"
  namespace_id          = module.namespace_main.resource_id
  default_message_ttl   = "P7D"
  max_size_in_megabytes = 1024
}

resource "azurerm_servicebus_subscription" "analytics_sub" {
  name                                 = "analytics-sub"
  topic_id                             = azurerm_servicebus_topic.events.id
  max_delivery_count                   = 10
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P1D"
}
