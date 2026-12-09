resource "azurerm_service_plan" "apps" {
  name                = "${var.prefix}-plan"
  location            = var.location
  resource_group_name = local.rg
  os_type             = "Linux"
  sku_name            = "S1"
  tags                = local.tags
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
resource "azurerm_linux_web_app" "api" {
  name                      = "${var.prefix}-api"
  location                  = var.location
  resource_group_name       = local.rg
  service_plan_id           = azurerm_service_plan.apps.id
  virtual_network_subnet_id = azurerm_subnet.integration.id
  https_only                = true
  identity { type = "SystemAssigned" }
  app_settings = {
    TENANT_ID                      = data.azurerm_client_config.current.tenant_id
    API_AUDIENCE                   = var.api_audience
    REDIS_HOST                     = azurerm_managed_redis.cache.hostname
    PGHOST                         = azurerm_postgresql_flexible_server.source.fqdn
    PGDATABASE                     = azurerm_postgresql_flexible_server_database.catalog.name
    PGUSER                         = "${var.prefix}-api"
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
    ENABLE_ORYX_BUILD              = "true"
  }
  site_config {
    always_on        = true
    ftps_state       = "Disabled"
    app_command_line = "gunicorn --bind=0.0.0.0:8000 api:app"
    application_stack { python_version = "3.12" }
  }
  tags = local.tags
}

resource "azapi_resource" "redis_user" {
  type                      = "Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments@2025-07-01"
  name                      = "api"
  parent_id                 = "${azurerm_managed_redis.cache.id}/databases/default"
  schema_validation_enabled = false
  body                      = jsonencode({ properties = { accessPolicyName = "default", user = { objectId = azurerm_linux_web_app.api.identity[0].principal_id } } })
}
output "web_app_name" { value = azurerm_linux_web_app.api.name }
output "app_object_id" { value = azurerm_linux_web_app.api.identity[0].principal_id }
output "postgres_host" { value = azurerm_postgresql_flexible_server.source.fqdn }
