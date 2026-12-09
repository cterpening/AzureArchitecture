variable "pdf_mail" {
  description = "Optional Office 365 PDF workflow. Supply an authorized connection in the same resource group and region, an approved sender and a deployed Document Intelligence model."
  type = object({
    connection_name = string
    trusted_sender  = string
    model_id        = optional(string, "prebuilt-invoice")
    start_intake    = optional(bool, false)
  })
  default = null
  validation {
    condition = var.pdf_mail == null ? true : (
      can(regex("^[a-zA-Z0-9_-]{1,80}$", var.pdf_mail.connection_name)) &&
      can(regex("^[^ @;,]+@[^ @;,]+[.][^ @;,]+$", var.pdf_mail.trusted_sender)) &&
      can(regex("^[a-zA-Z0-9][a-zA-Z0-9._-]{0,63}$", var.pdf_mail.model_id))
    )
    error_message = "Provide a connection name, a single sender email address and a valid model ID."
  }
}
locals {
  forms_enabled = var.pdf_mail != null
  forms_prefix  = "forms${substr(sha256("${local.resource_group_name}-${local.resource_suffix}"), 0, 15)}"
  forms_tags    = merge(local.common_tags, var.tags)
  host_roles    = toset(["Storage Blob Data Owner", "Storage Queue Data Contributor", "Storage Account Contributor"])
}

resource "azurerm_storage_account" "forms" {
  count                           = local.forms_enabled ? 1 : 0
  name                            = local.forms_prefix
  location                        = local.location
  resource_group_name             = azurerm_resource_group.main.name
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  account_kind                    = "StorageV2"
  is_hns_enabled                  = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  min_tls_version                 = "TLS1_2"
  tags                            = local.forms_tags
}

resource "azapi_resource" "forms_container" {
  for_each  = local.forms_enabled ? toset(["pdf-inbox", "pdf-pages", "pdf-results"]) : toset([])
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  name      = each.key
  parent_id = "${azurerm_storage_account.forms[0].id}/blobServices/default"
  body      = jsonencode({ properties = { publicAccess = "None" } })
}

resource "azurerm_cosmosdb_account" "forms" {
  count                         = local.forms_enabled ? 1 : 0
  name                          = "${local.forms_prefix}-db"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = local.location
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  local_authentication_disabled = true
  capabilities { name = "EnableServerless" }
  consistency_policy { consistency_level = "Session" }
  geo_location {
    location          = local.location
    failover_priority = 0
  }
  tags = local.forms_tags
}
resource "azurerm_cosmosdb_sql_database" "forms" {
  count               = local.forms_enabled ? 1 : 0
  name                = "forms"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.forms[0].name
}
resource "azurerm_cosmosdb_sql_container" "pages" {
  count                 = local.forms_enabled ? 1 : 0
  name                  = "pages"
  resource_group_name   = azurerm_resource_group.main.name
  account_name          = azurerm_cosmosdb_account.forms[0].name
  database_name         = azurerm_cosmosdb_sql_database.forms[0].name
  partition_key_paths   = ["/documentId"]
  partition_key_version = 2
}
resource "azurerm_service_plan" "forms" {
  count               = local.forms_enabled ? 1 : 0
  name                = "${local.forms_prefix}-plan"
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  os_type             = "Linux"
  sku_name            = "S1"
  tags                = local.forms_tags
}
resource "azurerm_linux_function_app" "forms" {
  count                         = local.forms_enabled ? 1 : 0
  name                          = "${local.forms_prefix}-worker"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = local.location
  service_plan_id               = azurerm_service_plan.forms[0].id
  storage_account_name          = azurerm_storage_account.forms[0].name
  storage_uses_managed_identity = true
  https_only                    = true
  functions_extension_version   = "~4"
  identity { type = "SystemAssigned" }
  site_config {
    always_on           = true
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
    application_stack { python_version = "3.12" }
  }
  app_settings = {
    DI_ENDPOINT                    = azurerm_cognitive_account.doc_intelligence.endpoint
    DI_MODEL                       = var.pdf_mail.model_id
    FORMS_BLOB_URL                 = azurerm_storage_account.forms[0].primary_blob_endpoint
    FORMS_COSMOS_URL               = azurerm_cosmosdb_account.forms[0].endpoint
    ENABLE_ORYX_BUILD              = "true"
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
  }
  tags = local.forms_tags
}

resource "azurerm_role_assignment" "forms_host" {
  for_each             = local.forms_enabled ? local.host_roles : toset([])
  scope                = azurerm_storage_account.forms[0].id
  role_definition_name = each.key
  principal_id         = azurerm_linux_function_app.forms[0].identity[0].principal_id
}
resource "azurerm_role_assignment" "forms_analyze" {
  count                = local.forms_enabled ? 1 : 0
  scope                = azurerm_cognitive_account.doc_intelligence.id
  role_definition_name = "Cognitive Services User"
  principal_id         = azurerm_linux_function_app.forms[0].identity[0].principal_id
}
resource "azurerm_cosmosdb_sql_role_assignment" "forms_writer" {
  count               = local.forms_enabled ? 1 : 0
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.forms[0].name
  scope               = "${azurerm_cosmosdb_account.forms[0].id}/dbs/forms/colls/${azurerm_cosmosdb_sql_container.pages[0].name}"
  role_definition_id  = "${azurerm_cosmosdb_account.forms[0].id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  principal_id        = azurerm_linux_function_app.forms[0].identity[0].principal_id
}

resource "azapi_resource" "mail_intake" {
  count     = local.forms_enabled ? 1 : 0
  type      = "Microsoft.Logic/workflows@2019-05-01"
  name      = "${local.forms_prefix}-intake"
  location  = local.location
  parent_id = azurerm_resource_group.main.id
  tags      = local.forms_tags
  identity { type = "SystemAssigned" }
  body = jsonencode({ properties = {
    state      = var.pdf_mail.start_intake ? "Enabled" : "Disabled"
    definition = jsondecode(file("${path.module}/workflows/mail-intake.json"))
    parameters = {
      "$connections" = { value = { office365 = {
        connectionId   = "${azurerm_resource_group.main.id}/providers/Microsoft.Web/connections/${var.pdf_mail.connection_name}"
        connectionName = var.pdf_mail.connection_name
        id             = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Web/locations/${local.location}/managedApis/office365"
      } } }
      trustedSender = { value = var.pdf_mail.trusted_sender }
      blobEndpoint  = { value = azurerm_storage_account.forms[0].primary_blob_endpoint }
    }
  } })
}
resource "azurerm_role_assignment" "mail_inbox" {
  count                = local.forms_enabled ? 1 : 0
  scope                = azapi_resource.forms_container["pdf-inbox"].id
  principal_id         = azapi_resource.mail_intake[0].identity[0].principal_id
  role_definition_name = "Storage Blob Data Contributor"
}

output "forms_function_name" {
  value = local.forms_enabled ? azurerm_linux_function_app.forms[0].name : null
}
