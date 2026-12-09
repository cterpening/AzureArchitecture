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
  location = var.primary_location
  tags     = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "premium"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

resource "azurerm_key_vault_key" "registry_cmk" {
  name         = "registry-cmk"
  key_vault_id = azurerm_key_vault.main.id
  key_type     = "RSA"
  key_size     = 2048

  key_opts = [
    "decrypt",
    "encrypt",
    "sign",
    "unwrapKey",
    "verify",
    "wrapKey",
  ]

  depends_on = [azurerm_role_assignment.deployer_kv_officer]
}

resource "azurerm_role_assignment" "deployer_kv_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Crypto Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "registry_kv_crypto" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Crypto Service Encryption User"
  principal_id         = azurerm_user_assigned_identity.registry.principal_id
}

module "registry_main" {
  depends_on = [azurerm_role_assignment.registry_kv_crypto]

  source  = "Azure/avm-res-containerregistry-registry/azurerm"
  version = "0.9.0"

  name                          = "acr${var.project_name}${local.resource_suffix}"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  tags                          = local.common_tags
  enable_telemetry              = var.enable_avm_telemetry
  sku                           = "Premium"
  admin_enabled                 = false
  public_network_access_enabled = var.public_network_access_enabled
  zone_redundancy_enabled       = true
  network_rule_bypass_option    = "AzureServices"
  retention_policy_in_days      = null
  managed_identities            = { user_assigned_resource_ids = [azurerm_user_assigned_identity.registry.id] }
  customer_managed_key          = { key_vault_resource_id = azurerm_key_vault.main.id, key_name = azurerm_key_vault_key.registry_cmk.name, key_version = azurerm_key_vault_key.registry_cmk.version, user_assigned_identity = { resource_id = azurerm_user_assigned_identity.registry.id } }
  georeplications               = [for region in var.replication_locations : { location = region, zone_redundancy_enabled = true, regional_endpoint_enabled = true, tags = local.common_tags }]
}
