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
  shared_access_key_enabled       = false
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
    SQL_HOST                       = nonsensitive(module.sql_sql.resource.fully_qualified_domain_name)
    TENANT_ID                      = data.azurerm_client_config.current.tenant_id
    API_AUDIENCE                   = var.api_audience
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
  app_settings = merge(local.settings, { COORDINATOR_URL = "https://${azurerm_linux_function_app.worker.default_hostname}" })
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
  public_network_access_enabled = false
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
}
resource "azapi_resource" "redis_user" {
  for_each                  = local.identities
  type                      = "Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments@2025-07-01"
  name                      = each.key
  parent_id                 = "${azurerm_managed_redis.cache.id}/databases/default"
  schema_validation_enabled = false
  body                      = jsonencode({ properties = { accessPolicyName = "default", user = { objectId = each.value } } })
}
