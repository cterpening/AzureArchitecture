variable "outbox_producer_object_id" {
  type        = string
  default     = null
  description = "Enable the transactional outbox and grant this existing Entra principal access to contact-events."
  validation {
    condition     = var.outbox_producer_object_id == null ? true : can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.outbox_producer_object_id))
    error_message = "Supply the producer principal's Entra object ID."
  }
}
locals {
  outbox_enabled    = var.outbox_producer_object_id != null
  outbox_prefix     = "outbox${substr(sha256(local.account_name), 0, 16)}"
  outbox_partitions = { contact-events = "/contactId", contact-views = "/contactId", outbox-leases = "/id" }
  outbox_roles = {
    source   = { container = "contact-events", role = "00000000-0000-0000-0000-000000000001" }
    producer = { container = "contact-events", role = "00000000-0000-0000-0000-000000000002" }
    leases   = { container = "outbox-leases", role = "00000000-0000-0000-0000-000000000002" }
    views    = { container = "contact-views", role = "00000000-0000-0000-0000-000000000002" }
  }
}
resource "azurerm_cosmosdb_sql_container" "outbox" {
  for_each              = local.outbox_enabled ? local.outbox_partitions : {}
  name                  = each.key
  resource_group_name   = azurerm_resource_group.main.name
  account_name          = azurerm_cosmosdb_account.main.name
  database_name         = azurerm_cosmosdb_sql_database.main.name
  partition_key_paths   = [each.value]
  partition_key_version = 2
  default_ttl           = each.key == "contact-events" ? -1 : null
}
resource "azurerm_servicebus_namespace" "outbox" {
  count               = local.outbox_enabled ? 1 : 0
  name                = "${local.outbox_prefix}-bus"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "Standard"
  local_auth_enabled  = false
  minimum_tls_version = "1.2"
  tags                = local.tags
}
resource "azurerm_servicebus_topic" "events" {
  count                                   = local.outbox_enabled ? 1 : 0
  name                                    = "contact-events"
  namespace_id                            = azurerm_servicebus_namespace.outbox[0].id
  requires_duplicate_detection            = true
  duplicate_detection_history_time_window = "PT10M"
  default_message_ttl                     = "P14D"
}
resource "azurerm_servicebus_subscription" "view" {
  count                                = local.outbox_enabled ? 1 : 0
  name                                 = "contact-view"
  topic_id                             = azurerm_servicebus_topic.events[0].id
  requires_session                     = true
  default_message_ttl                  = "P14D"
  max_delivery_count                   = 10
  dead_lettering_on_message_expiration = true
}
resource "azurerm_storage_account" "outbox" {
  count                           = local.outbox_enabled ? 1 : 0
  name                            = local.outbox_prefix
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  tags                            = local.tags
}
resource "azurerm_service_plan" "outbox" {
  count               = local.outbox_enabled ? 1 : 0
  name                = "${local.outbox_prefix}-plan"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = "S1"
  tags                = local.tags
}
resource "azurerm_linux_function_app" "outbox" {
  count                         = local.outbox_enabled ? 1 : 0
  name                          = "${local.outbox_prefix}-worker"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  service_plan_id               = azurerm_service_plan.outbox[0].id
  storage_account_name          = azurerm_storage_account.outbox[0].name
  storage_uses_managed_identity = true
  https_only                    = true
  functions_extension_version   = "~4"
  identity { type = "SystemAssigned" }
  site_config {
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
    always_on           = true
    application_stack { python_version = "3.12" }
  }
  app_settings = {
    DATABASE                       = azurerm_cosmosdb_sql_database.main.name
    COSMOS__accountEndpoint        = azurerm_cosmosdb_account.main.endpoint
    BUS__fullyQualifiedNamespace   = "${azurerm_servicebus_namespace.outbox[0].name}.servicebus.windows.net"
    ENABLE_ORYX_BUILD              = "true"
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
  }
  tags = local.tags
}
resource "azurerm_cosmosdb_sql_role_assignment" "outbox" {
  for_each            = local.outbox_enabled ? local.outbox_roles : {}
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  scope               = "${azurerm_cosmosdb_account.main.id}/dbs/${azurerm_cosmosdb_sql_database.main.name}/colls/${azurerm_cosmosdb_sql_container.outbox[each.value.container].name}"
  role_definition_id  = "${azurerm_cosmosdb_account.main.id}/sqlRoleDefinitions/${each.value.role}"
  principal_id        = each.key == "producer" ? var.outbox_producer_object_id : azurerm_linux_function_app.outbox[0].identity[0].principal_id
}
resource "azurerm_role_assignment" "outbox_host" {
  count                = local.outbox_enabled ? 1 : 0
  scope                = azurerm_storage_account.outbox[0].id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_linux_function_app.outbox[0].identity[0].principal_id
}
resource "azurerm_role_assignment" "outbox_send" {
  count                = local.outbox_enabled ? 1 : 0
  scope                = azurerm_servicebus_topic.events[0].id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = azurerm_linux_function_app.outbox[0].identity[0].principal_id
}
resource "azurerm_role_assignment" "outbox_receive" {
  count                = local.outbox_enabled ? 1 : 0
  scope                = azurerm_servicebus_subscription.view[0].id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = azurerm_linux_function_app.outbox[0].identity[0].principal_id
}
output "outbox_worker_name" {
  value = try(azurerm_linux_function_app.outbox[0].name, null)
}
