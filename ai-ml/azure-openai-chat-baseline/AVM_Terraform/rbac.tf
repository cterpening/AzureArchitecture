# Role Assignment: App Service -> Azure OpenAI (Cognitive Services OpenAI User)
resource "azurerm_role_assignment" "app_service_to_openai" {
  scope                = azurerm_cognitive_account.openai.id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# Role Assignment: App Service -> Cognitive Search (Search Index Data Reader)
resource "azurerm_role_assignment" "app_service_to_search_reader" {
  scope                = module.search_main.resource_id
  role_definition_name = "Search Index Data Reader"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# Role Assignment: App Service -> Cognitive Search (Search Index Data Contributor)
resource "azurerm_role_assignment" "app_service_to_search_contributor" {
  scope                = module.search_main.resource_id
  role_definition_name = "Search Index Data Contributor"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# Role Assignment: App Service -> Cosmos DB (Cosmos DB Built-in Data Contributor)
resource "azurerm_cosmosdb_sql_role_assignment" "app_service_to_cosmos" {
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  role_definition_id  = "${azurerm_cosmosdb_account.main.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  principal_id        = azurerm_linux_web_app.main.identity[0].principal_id
  scope               = azurerm_cosmosdb_account.main.id
}

# Role Assignment: App Service -> Storage Account (Storage Blob Data Contributor)
resource "azurerm_role_assignment" "app_service_to_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# Role Assignment: App Service -> Content Safety (if enabled)
resource "azurerm_role_assignment" "app_service_to_content_safety" {
  count                = var.enable_content_safety ? 1 : 0
  scope                = azurerm_cognitive_account.content_safety[0].id
  role_definition_name = "Cognitive Services User"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# Role Assignment: Search Service -> Storage Account (Storage Blob Data Reader)
# This allows Search to index documents from blob storage
resource "azurerm_role_assignment" "search_to_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = nonsensitive(module.search_main.resource.identity[0].principal_id)
}

# Role Assignment: Search Service -> Azure OpenAI (for integrated vectorization)
resource "azurerm_role_assignment" "search_to_openai" {
  scope                = azurerm_cognitive_account.openai.id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = nonsensitive(module.search_main.resource.identity[0].principal_id)
}
