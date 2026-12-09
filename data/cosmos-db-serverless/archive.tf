variable "archive" {
  description = "Optional hot Cosmos to dual-region Table archive. Enable expiry after verifying replication."
  type = object({
    producer_object_id = string
    secondary_location = optional(string, "westus2")
    start_purge        = optional(bool, false)
  })
  default = null
  validation {
    condition     = var.archive == null ? true : can(regex("^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$", var.archive.producer_object_id))
    error_message = "Supply the producer's Entra principal object ID."
  }
}
locals {
  archive_prefix  = "arc${substr(sha256(local.account_name), 0, 14)}"
  archive_regions = var.archive == null ? {} : { primary = local.location, secondary = var.archive.secondary_location }
  archive_jobs    = var.archive == null ? toset([]) : toset(["replica", "purger"])
  archive_parts   = var.archive == null ? {} : { archive-hot = "/tenantId", archive-leases = "/id", archive-scan = "/id" }
  archive_access = var.archive == null ? {} : {
    write      = { principal = "producer", container = "archive-hot", role = "2" }
    read       = { principal = "replica", container = "archive-hot", role = "1" }
    checkpoint = { principal = "replica", container = "archive-leases", role = "2" }
    expire     = { principal = "purger", container = "archive-hot", role = "2" }
    sweep      = { principal = "purger", container = "archive-scan", role = "2" }
  }
}
resource "azurerm_storage_account" "archive" {
  for_each                        = local.archive_regions
  name                            = "${local.archive_prefix}${each.key == "primary" ? "p" : "s"}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = each.value
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  account_kind                    = "StorageV2"
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  tags                            = local.tags
  lifecycle {
    precondition {
      condition     = lower(replace(var.archive.secondary_location, " ", "")) != lower(replace(var.location, " ", ""))
      error_message = "The archive replicas require two distinct Azure regions."
    }
  }
}
resource "azapi_resource" "archive_table" {
  for_each  = local.archive_regions
  type      = "Microsoft.Storage/storageAccounts/tableServices/tables@2023-05-01"
  parent_id = "${azurerm_storage_account.archive[each.key].id}/tableServices/default"
  name      = "Archive"
  body      = jsonencode({ properties = {} })
}
resource "azurerm_cosmosdb_sql_container" "archive" {
  for_each              = local.archive_parts
  name                  = each.key
  account_name          = azurerm_cosmosdb_account.main.name
  database_name         = azurerm_cosmosdb_sql_database.main.name
  resource_group_name   = azurerm_resource_group.main.name
  partition_key_paths   = [each.value]
  partition_key_version = 2
}
resource "azurerm_service_plan" "archive" {
  count               = var.archive == null ? 0 : 1
  name                = "${local.archive_prefix}-plan"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "S1"
  os_type             = "Linux"
  tags                = local.tags
}
resource "azurerm_linux_function_app" "archive" {
  for_each                      = local.archive_jobs
  name                          = "${local.archive_prefix}-${each.key}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  service_plan_id               = azurerm_service_plan.archive[0].id
  storage_account_name          = azurerm_storage_account.archive["primary"].name
  storage_uses_managed_identity = true
  functions_extension_version   = "~4"
  https_only                    = true
  identity { type = "SystemAssigned" }
  site_config {
    always_on           = true
    minimum_tls_version = "1.2"
    ftps_state          = "Disabled"
    application_stack { python_version = "3.12" }
  }
  app_settings = {
    ARCHIVE_ROLE                   = each.key
    DATABASE                       = azurerm_cosmosdb_sql_database.main.name
    COSMOS__accountEndpoint        = azurerm_cosmosdb_account.main.endpoint
    PRIMARY_TABLE_ENDPOINT         = azurerm_storage_account.archive["primary"].primary_table_endpoint
    SECONDARY_TABLE_ENDPOINT       = azurerm_storage_account.archive["secondary"].primary_table_endpoint
    "AzureWebJobs.purger.Disabled" = tostring(!var.archive.start_purge)
    ENABLE_ORYX_BUILD              = "true"
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
  }
  tags = local.tags
}
resource "azurerm_cosmosdb_sql_role_assignment" "archive" {
  for_each            = local.archive_access
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  scope               = "${azurerm_cosmosdb_account.main.id}/dbs/${azurerm_cosmosdb_sql_database.main.name}/colls/${azurerm_cosmosdb_sql_container.archive[each.value.container].name}"
  role_definition_id  = "${azurerm_cosmosdb_account.main.id}/sqlRoleDefinitions/00000000-0000-0000-0000-00000000000${each.value.role}"
  principal_id        = each.value.principal == "producer" ? var.archive.producer_object_id : azurerm_linux_function_app.archive[each.value.principal].identity[0].principal_id
}
resource "azurerm_role_assignment" "archive_host" {
  for_each             = local.archive_jobs
  scope                = azurerm_storage_account.archive["primary"].id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_linux_function_app.archive[each.key].identity[0].principal_id
}
resource "azurerm_role_assignment" "archive_writer" {
  for_each             = local.archive_regions
  scope                = azapi_resource.archive_table[each.key].id
  role_definition_name = "Storage Table Data Contributor"
  principal_id         = azurerm_linux_function_app.archive["replica"].identity[0].principal_id
}
resource "azurerm_role_assignment" "archive_reader" {
  for_each             = local.archive_regions
  scope                = azapi_resource.archive_table[each.key].id
  role_definition_name = "Storage Table Data Reader"
  principal_id         = azurerm_linux_function_app.archive["purger"].identity[0].principal_id
}
output "archive_function_names" {
  value = { for key, worker in azurerm_linux_function_app.archive : key => worker.name }
}
