variable "polyglot" {
  description = "Existing Cosmos DB for NoSQL account, API Management gateway and two Entra-protected service hosts in the SQL resource group."
  type = object({
    cosmos_account       = string
    apim_service         = string
    catalog_principal_id = string
    catalog_host         = string
    orders_host          = string
    catalog_app_id       = string
    orders_app_id        = string
  })
  default = null
  validation {
    condition = var.polyglot == null ? true : (
      alltrue([for host in [var.polyglot.catalog_host, var.polyglot.orders_host] : can(regex("^[a-zA-Z0-9-]+([.][a-zA-Z0-9-]+)+$", host))]) &&
      var.polyglot.catalog_host != var.polyglot.orders_host &&
      alltrue([for id in [var.polyglot.catalog_app_id, var.polyglot.orders_app_id, var.polyglot.catalog_principal_id] : can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", id))]) &&
      var.polyglot.catalog_app_id != var.polyglot.orders_app_id
    )
    error_message = "Supply distinct backend DNS names and application IDs, and a valid catalog managed identity object ID."
  }
}

locals {
  commerce_apis = var.polyglot == null ? {} : {
    catalog = { host = var.polyglot.catalog_host, audience = var.polyglot.catalog_app_id }
    orders  = { host = var.polyglot.orders_host, audience = var.polyglot.orders_app_id }
  }
}

data "azurerm_client_config" "commerce" {
  count = var.polyglot == null ? 0 : 1
}

locals {
  commerce_account_id = var.polyglot == null ? null : "/subscriptions/${data.azurerm_client_config.commerce[0].subscription_id}/resourceGroups/${var.resource_group_name}/providers/Microsoft.DocumentDB/databaseAccounts/${var.polyglot.cosmos_account}"
}

resource "azurerm_cosmosdb_sql_database" "commerce" {
  count               = var.polyglot == null ? 0 : 1
  name                = "commerce"
  resource_group_name = var.resource_group_name
  account_name        = var.polyglot.cosmos_account
}

resource "azurerm_cosmosdb_sql_container" "products" {
  count                 = var.polyglot == null ? 0 : 1
  name                  = "products"
  resource_group_name   = var.resource_group_name
  account_name          = var.polyglot.cosmos_account
  database_name         = azurerm_cosmosdb_sql_database.commerce[0].name
  partition_key_paths   = ["/sku"]
  partition_key_version = 2
}

resource "azurerm_cosmosdb_sql_role_assignment" "catalog" {
  count               = var.polyglot == null ? 0 : 1
  resource_group_name = var.resource_group_name
  account_name        = var.polyglot.cosmos_account
  role_definition_id  = "${local.commerce_account_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000001"
  scope               = "${local.commerce_account_id}/dbs/${azurerm_cosmosdb_sql_database.commerce[0].name}/colls/${azurerm_cosmosdb_sql_container.products[0].name}"
  principal_id        = var.polyglot.catalog_principal_id
}

resource "azurerm_api_management_api" "commerce" {
  for_each              = local.commerce_apis
  name                  = "commerce-${each.key}"
  resource_group_name   = var.resource_group_name
  api_management_name   = var.polyglot.apim_service
  revision              = "1"
  display_name          = "Commerce ${each.key}"
  path                  = "shop/${each.key}"
  protocols             = ["https"]
  service_url           = "https://${each.value.host}"
  subscription_required = true

  import {
    content_format = "openapi+json"
    content_value  = file("${path.module}/../polyglot/${each.key}.openapi.json")
  }
}

resource "azurerm_api_management_api_policy" "commerce" {
  for_each            = local.commerce_apis
  api_name            = azurerm_api_management_api.commerce[each.key].name
  api_management_name = var.polyglot.apim_service
  resource_group_name = var.resource_group_name
  xml_content         = replace(file("${path.module}/../polyglot/backend-policy.xml"), "{application-id}", each.value.audience)
}
