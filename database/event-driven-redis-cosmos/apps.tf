resource "azurerm_service_plan" "apps" {
  name                = "${var.prefix}-plan"
  location            = var.location
  resource_group_name = local.rg
  os_type             = "Linux"
  sku_name            = "S1"
  tags                = local.tags
}
resource "azurerm_storage_account" "host" {
  name                            = "${var.prefix}host"
  resource_group_name             = local.rg
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags
}
resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "${var.prefix}-logs"
  location            = var.location
  resource_group_name = local.rg
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "${var.prefix}-insights"
  location            = var.location
  resource_group_name = local.rg
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = local.tags
}
locals {
  settings = merge({
    REDIS_HOST                     = azurerm_managed_redis.cache.hostname
    COSMOS__accountEndpoint        = azurerm_cosmosdb_account.source.endpoint
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
    ENABLE_ORYX_BUILD              = "true"
  }, var.enable_monitoring ? { APPLICATIONINSIGHTS_CONNECTION_STRING = azurerm_application_insights.main[0].connection_string } : {})
}
resource "azurerm_linux_web_app" "api" {
  name                      = "${var.prefix}-api"
  location                  = var.location
  resource_group_name       = local.rg
  service_plan_id           = azurerm_service_plan.apps.id
  virtual_network_subnet_id = azurerm_subnet.integration.id
  https_only                = true
  identity { type = "SystemAssigned" }
  app_settings = merge(local.settings, { TENANT_ID = data.azurerm_client_config.current.tenant_id, API_AUDIENCE = var.api_audience })
  site_config {
    always_on        = true
    ftps_state       = "Disabled"
    app_command_line = "gunicorn --bind=0.0.0.0:8000 api:app"
    application_stack { python_version = "3.12" }
  }
  tags = local.tags
}
resource "azurerm_linux_function_app" "worker" {
  name                          = "${var.prefix}-worker"
  location                      = var.location
  resource_group_name           = local.rg
  service_plan_id               = azurerm_service_plan.apps.id
  virtual_network_subnet_id     = azurerm_subnet.integration.id
  storage_account_name          = azurerm_storage_account.host.name
  storage_uses_managed_identity = true
  functions_extension_version   = "~4"
  https_only                    = true
  identity { type = "SystemAssigned" }
  app_settings = local.settings
  site_config {
    always_on  = true
    ftps_state = "Disabled"
    application_stack { python_version = "3.12" }
  }
  tags = local.tags
}
resource "azurerm_role_assignment" "host_blobs" {
  scope                = azurerm_storage_account.host.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_linux_function_app.worker.identity[0].principal_id
}
locals {
  identities = { api = azurerm_linux_web_app.api.identity[0].principal_id, worker = azurerm_linux_function_app.worker.identity[0].principal_id }
  grants = {
    api_items       = { app = "api", container = "items", role = "00000000-0000-0000-0000-000000000002" }
    worker_items    = { app = "worker", container = "items", role = "00000000-0000-0000-0000-000000000001" }
    worker_leases   = { app = "worker", container = "leases", role = "00000000-0000-0000-0000-000000000002" }
    worker_failures = { app = "worker", container = "failures", role = "00000000-0000-0000-0000-000000000002" }
  }
}
resource "azurerm_cosmosdb_sql_role_assignment" "apps" {
  for_each            = local.grants
  resource_group_name = local.rg
  account_name        = azurerm_cosmosdb_account.source.name
  scope               = "${azurerm_cosmosdb_account.source.id}/dbs/catalog/colls/${azurerm_cosmosdb_sql_container.containers[each.value.container].name}"
  role_definition_id  = "${azurerm_cosmosdb_account.source.id}/sqlRoleDefinitions/${each.value.role}"
  principal_id        = local.identities[each.value.app]
}
resource "azapi_resource" "redis_user" {
  for_each                  = local.identities
  type                      = "Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments@2025-07-01"
  name                      = each.key
  parent_id                 = "${azurerm_managed_redis.cache.id}/databases/default"
  schema_validation_enabled = false
  body                      = jsonencode({ properties = { accessPolicyName = "default", user = { objectId = each.value } } })
}
