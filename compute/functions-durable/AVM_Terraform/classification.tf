variable "document_classifier_id" {
  description = "Immutable trained custom classifier ID. Set this to provision the optional document workflow."
  type        = string
  default     = null
  validation {
    condition     = var.document_classifier_id == null ? true : can(regex("^[a-zA-Z0-9][a-zA-Z0-9._~-]{1,63}$", var.document_classifier_id))
    error_message = "Use a 2-64 character Document Intelligence classifier ID."
  }
}

locals {
  classify    = var.document_classifier_id != null
  class_name  = "docs-${var.workload}-${var.environment}"
  class_count = local.classify ? 1 : 0
}

resource "azurerm_storage_container" "documents" {
  count                 = local.class_count
  name                  = "incoming-documents"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_servicebus_namespace" "documents" {
  count               = local.class_count
  name                = local.class_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "Standard"
  local_auth_enabled  = false
  minimum_tls_version = "1.2"
  tags                = local.tags
}

resource "azurerm_servicebus_queue" "classify" {
  count                                = local.class_count
  name                                 = "classify"
  namespace_id                         = azurerm_servicebus_namespace.documents[0].id
  max_delivery_count                   = 5
  dead_lettering_on_message_expiration = true
}

module "cognitive_classifier" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  count                 = local.class_count
  name                  = local.class_name
  location              = azurerm_resource_group.main.location
  kind                  = "FormRecognizer"
  sku_name              = "S0"
  custom_subdomain_name = local.class_name
  local_auth_enabled    = false
  tags                  = local.tags
  parent_id             = azurerm_resource_group.main.id
  enable_telemetry      = var.enable_avm_telemetry
}

resource "azurerm_cosmosdb_account" "metadata" {
  count                         = local.class_count
  name                          = local.class_name
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  local_authentication_disabled = true
  tags                          = local.tags

  capabilities { name = "EnableServerless" }
  consistency_policy { consistency_level = "Session" }
  geo_location {
    location          = azurerm_resource_group.main.location
    failover_priority = 0
  }
}

resource "azurerm_cosmosdb_sql_database" "documents" {
  count               = local.class_count
  name                = "documents"
  account_name        = azurerm_cosmosdb_account.metadata[0].name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_cosmosdb_sql_container" "manifests" {
  count               = local.class_count
  name                = "manifests"
  account_name        = azurerm_cosmosdb_account.metadata[0].name
  resource_group_name = azurerm_resource_group.main.name
  database_name       = azurerm_cosmosdb_sql_database.documents[0].name
  partition_key_paths = ["/id"]
}

resource "azurerm_role_assignment" "read_documents" {
  count                = local.class_count
  role_definition_name = "Storage Blob Data Reader"
  scope                = azurerm_storage_container.documents[0].resource_manager_id
  principal_id         = module.function_main.system_assigned_mi_principal_id
}

resource "azurerm_role_assignment" "receive_commands" {
  count                = local.class_count
  role_definition_name = "Azure Service Bus Data Receiver"
  scope                = azurerm_servicebus_queue.classify[0].id
  principal_id         = module.function_main.system_assigned_mi_principal_id
}

resource "azurerm_role_assignment" "classify_documents" {
  count                = local.class_count
  role_definition_name = "Cognitive Services User"
  scope                = module.cognitive_classifier[0].resource_id
  principal_id         = module.function_main.system_assigned_mi_principal_id
}

resource "azurerm_cosmosdb_sql_role_assignment" "write_manifest" {
  count               = local.class_count
  account_name        = azurerm_cosmosdb_account.metadata[0].name
  resource_group_name = azurerm_resource_group.main.name
  role_definition_id  = "${azurerm_cosmosdb_account.metadata[0].id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  scope               = "${azurerm_cosmosdb_account.metadata[0].id}/dbs/${azurerm_cosmosdb_sql_database.documents[0].name}/colls/${azurerm_cosmosdb_sql_container.manifests[0].name}"
  principal_id        = module.function_main.system_assigned_mi_principal_id
}
