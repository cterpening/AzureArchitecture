resource "azurerm_cosmosdb_account" "data" {
  name                               = "db-${var.name}"
  location                           = var.location
  resource_group_name                = azurerm_resource_group.main.name
  offer_type                         = "Standard"
  kind                               = "GlobalDocumentDB"
  public_network_access_enabled      = false
  local_authentication_enabled       = false
  access_key_metadata_writes_enabled = false
  minimal_tls_version                = "Tls12"
  consistency_policy { consistency_level = "Session" }
  geo_location {
    zone_redundant    = var.high_availability_enabled
    location          = var.location
    failover_priority = 0
  }
  tags = local.tags
}
resource "azurerm_cosmosdb_sql_database" "catalog" {
  name                = "catalog"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.data.name
}
resource "azurerm_cosmosdb_sql_container" "items" {
  name                  = "items"
  resource_group_name   = azurerm_resource_group.main.name
  account_name          = azurerm_cosmosdb_account.data.name
  database_name         = azurerm_cosmosdb_sql_database.catalog.name
  partition_key_paths   = ["/partition"]
  partition_key_version = 2
  throughput            = 400
}
resource "azurerm_cosmosdb_sql_role_assignment" "api_read" {
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.data.name
  role_definition_id  = "${azurerm_cosmosdb_account.data.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000001"
  scope               = "${azurerm_cosmosdb_account.data.id}/dbs/${azurerm_cosmosdb_sql_database.catalog.name}/colls/${azurerm_cosmosdb_sql_container.items.name}"
  principal_id        = azurerm_user_assigned_identity.app["api"].principal_id
}
resource "azurerm_private_dns_zone" "cosmos" {
  name                = "privatelink.documents.azure.com"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "cosmos" {
  name                = "workload"
  private_dns_zone_id = azurerm_private_dns_zone.cosmos.id
  virtual_network_id  = azurerm_virtual_network.main.id
  tags                = local.tags
}
resource "azurerm_private_endpoint" "cosmos" {
  name                = "pe-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.main["endpoints"].id
  private_service_connection {
    name                           = "sql-api"
    private_connection_resource_id = azurerm_cosmosdb_account.data.id
    subresource_names              = ["Sql"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "private"
    private_dns_zone_ids = [azurerm_private_dns_zone.cosmos.id]
  }
  tags = local.tags
}
