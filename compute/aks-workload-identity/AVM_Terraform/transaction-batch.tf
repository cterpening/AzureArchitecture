variable "transaction_batch" {
  description = "Premium JMS namespace name and existing Azure SQL Managed Instance hostname/database for transaction batch workers."
  type = object({
    namespace_name = string
    sql_host       = string
    database       = string
  })
  default = null
  validation {
    condition = var.transaction_batch == null ? true : (
      can(regex("^[a-z][a-z0-9-]{4,47}[a-z0-9]$", var.transaction_batch.namespace_name)) &&
      can(regex("^[a-z0-9.-]+\\.database\\.windows\\.net$", var.transaction_batch.sql_host)) &&
      can(regex("^[A-Za-z][A-Za-z0-9_]{0,63}$", var.transaction_batch.database))
    )
    error_message = "Supply a Service Bus namespace name and an existing public-Azure SQL Managed Instance DNS name and database."
  }
}
resource "azurerm_servicebus_namespace" "batch" {
  count                        = var.transaction_batch == null ? 0 : 1
  name                         = var.transaction_batch.namespace_name
  resource_group_name          = azurerm_resource_group.rg.name
  location                     = azurerm_resource_group.rg.location
  sku                          = "Premium"
  capacity                     = 1
  premium_messaging_partitions = 1
  local_auth_enabled           = false
  tags                         = local.tags
}
resource "azurerm_servicebus_queue" "batch" {
  count                                = length(azurerm_servicebus_namespace.batch)
  name                                 = "transfers"
  namespace_id                         = azurerm_servicebus_namespace.batch[0].id
  lock_duration                        = "PT1M"
  max_delivery_count                   = 8
  dead_lettering_on_message_expiration = true
}
resource "azurerm_user_assigned_identity" "batch" {
  count               = length(azurerm_servicebus_namespace.batch)
  name                = "id-${local.prefix}-transfers"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  tags                = local.tags
}
resource "azurerm_federated_identity_credential" "batch" {
  count               = length(azurerm_servicebus_namespace.batch)
  name                = "transfer-workers"
  audience            = ["api://AzureADTokenExchange"]
  issuer              = module.cluster_aks.oidc_issuer_profile_issuer_url
  parent_id           = azurerm_user_assigned_identity.batch[0].id
  resource_group_name = azurerm_resource_group.rg.name
  subject             = "system:serviceaccount:batch:transfer-worker"
}
resource "azurerm_role_assignment" "batch_receiver" {
  count                = length(azurerm_servicebus_namespace.batch)
  scope                = azurerm_servicebus_queue.batch[0].id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = azurerm_user_assigned_identity.batch[0].principal_id
  principal_type       = "ServicePrincipal"
}
output "transaction_batch_contract" {
  value = var.transaction_batch == null ? null : {
    brokerHost  = "${var.transaction_batch.namespace_name}.servicebus.windows.net"
    queue       = azurerm_servicebus_queue.batch[0].name
    clientId    = azurerm_user_assigned_identity.batch[0].client_id
    principalId = azurerm_user_assigned_identity.batch[0].principal_id
    sqlHost     = var.transaction_batch.sql_host
    database    = var.transaction_batch.database
  }
}
