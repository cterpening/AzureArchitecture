# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "standard"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

resource "azurerm_role_assignment" "deployer_kv_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = "placeholder-rotate-me"
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.deployer_kv_admin]
}

resource "azurerm_role_assignment" "appconfig_kv_reader" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.appconfig.principal_id
}

module "appconfig_main" {
  source  = "Azure/avm-res-appconfiguration-configurationstore/azure"
  version = "0.6.0"

  name                          = "appcs-${var.project_name}-${var.environment}-${local.resource_suffix}"
  tags                          = local.common_tags
  enable_telemetry              = var.enable_avm_telemetry
  location                      = azurerm_resource_group.main.location
  resource_group_resource_id    = azurerm_resource_group.main.id
  local_auth_enabled            = false
  public_network_access_enabled = true
  purge_protection_enabled      = var.sku == "standard" ? true : false
  soft_delete_retention_days    = var.sku == "standard" ? 7 : null
  sku                           = var.sku
  managed_identities            = { user_assigned_resource_ids = [azurerm_user_assigned_identity.appconfig.id] }
}

resource "azurerm_role_assignment" "deployer_appconfig_owner" {
  scope                = module.appconfig_main.resource_id
  role_definition_name = "App Configuration Data Owner"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_app_configuration_key" "api_base_url" {
  configuration_store_id = module.appconfig_main.resource_id
  key                    = "api:baseUrl"
  label                  = var.environment
  value                  = "https://api.${var.project_name}.example.com"
  content_type           = "text/plain"

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

resource "azurerm_app_configuration_key" "max_retry_count" {
  configuration_store_id = module.appconfig_main.resource_id
  key                    = "api:maxRetryCount"
  label                  = var.environment
  value                  = "3"
  content_type           = "application/json"

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

resource "azurerm_app_configuration_key" "db_password_ref" {
  configuration_store_id = module.appconfig_main.resource_id
  key                    = "db:password"
  label                  = var.environment
  type                   = "vault"
  vault_key_reference    = azurerm_key_vault_secret.db_password.versionless_id
  content_type           = "application/vnd.microsoft.appconfig.keyvaultref+json;charset=utf-8"

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

resource "azurerm_app_configuration_feature" "beta_ui" {
  configuration_store_id = module.appconfig_main.resource_id
  description            = "Enables the redesigned beta UI experience"
  name                   = "BetaUI"
  label                  = var.environment
  enabled                = false

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

resource "azurerm_app_configuration_feature" "dark_mode" {
  configuration_store_id = module.appconfig_main.resource_id
  description            = "Enables dark mode theme for all users"
  name                   = "DarkMode"
  label                  = var.environment
  enabled                = true

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}
