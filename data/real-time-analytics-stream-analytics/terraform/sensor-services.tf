variable "sensor_services" {
  description = "Existing Cosmos NoSQL and PostgreSQL Flexible Server in one data resource group, plus the ingest/relay principal."
  type = object({
    resource_group        = string
    cosmos_account        = string
    postgres_server       = string
    workload_principal_id = string
  })
  default = null
}

data "azurerm_cosmosdb_account" "sensor" {
  count               = var.sensor_services == null ? 0 : 1
  name                = var.sensor_services.cosmos_account
  resource_group_name = var.sensor_services.resource_group
}

data "azurerm_postgresql_flexible_server" "sensor" {
  count               = var.sensor_services == null ? 0 : 1
  name                = var.sensor_services.postgres_server
  resource_group_name = var.sensor_services.resource_group
}

resource "azurerm_cosmosdb_sql_database" "sensor" {
  count               = var.sensor_services == null ? 0 : 1
  name                = "sensorstream"
  account_name        = var.sensor_services.cosmos_account
  resource_group_name = var.sensor_services.resource_group
}

resource "azurerm_cosmosdb_sql_container" "readings" {
  count                 = var.sensor_services == null ? 0 : 1
  name                  = "readings"
  account_name          = var.sensor_services.cosmos_account
  resource_group_name   = var.sensor_services.resource_group
  database_name         = azurerm_cosmosdb_sql_database.sensor[0].name
  partition_key_paths   = ["/sensorId"]
  partition_key_version = 2
}

resource "azurerm_cosmosdb_sql_role_assignment" "sensor_writer" {
  count               = var.sensor_services == null ? 0 : 1
  resource_group_name = var.sensor_services.resource_group
  account_name        = var.sensor_services.cosmos_account
  principal_id        = var.sensor_services.workload_principal_id
  role_definition_id  = "${data.azurerm_cosmosdb_account.sensor[0].id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  scope               = "${data.azurerm_cosmosdb_account.sensor[0].id}/dbs/${azurerm_cosmosdb_sql_database.sensor[0].name}/colls/${azurerm_cosmosdb_sql_container.readings[0].name}"
}

resource "azurerm_postgresql_flexible_server_database" "sensor" {
  count     = var.sensor_services == null ? 0 : 1
  name      = "sensorstream"
  server_id = data.azurerm_postgresql_flexible_server.sensor[0].id
  charset   = "UTF8"
  collation = "en_US.utf8"
}
