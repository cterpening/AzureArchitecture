# ============================================================================
# RBAC Role Assignments
# ============================================================================

# RBAC - Event Grid Data Sender for Event Grid Processor Function
resource "azurerm_role_assignment" "eventgrid_sender" {
  scope                = azurerm_eventgrid_topic.main.id
  role_definition_name = "EventGrid Data Sender"
  principal_id         = azurerm_function_app_flex_consumption.eventgrid_processor.identity[0].principal_id
}

# RBAC - Service Bus Data Owner for Event Grid Processor Function
resource "azurerm_role_assignment" "servicebus_owner_eg" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.eventgrid_processor.identity[0].principal_id
}

# RBAC - Service Bus Data Owner for Service Bus Processor Function
resource "azurerm_role_assignment" "servicebus_owner_sb" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.servicebus_processor.identity[0].principal_id
}

# RBAC - Host storage for the Event Grid processor
resource "azurerm_role_assignment" "storage_contributor" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.eventgrid_processor.identity[0].principal_id
}

# RBAC - Key Vault Secrets User for Event Grid Processor Function
resource "azurerm_role_assignment" "keyvault_secrets_eg" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_function_app_flex_consumption.eventgrid_processor.identity[0].principal_id
}

# RBAC - Key Vault Secrets User for Service Bus Processor Function
resource "azurerm_role_assignment" "keyvault_secrets_sb" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_function_app_flex_consumption.servicebus_processor.identity[0].principal_id
}

# RBAC - Logic App Service Bus Data Owner (if enabled)
resource "azurerm_role_assignment" "logic_app_servicebus" {
  count                = var.enable_logic_apps ? 1 : 0
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_logic_app_workflow.main[0].identity[0].principal_id
}
resource "azurerm_role_assignment" "servicebus_host_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.servicebus_processor.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
