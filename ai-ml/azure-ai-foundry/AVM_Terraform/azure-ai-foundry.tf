# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                     = "staifoundry${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = local.tags
}

resource "azurerm_key_vault" "main" {
  name                = "kv-ai-foundry-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "standard"
  tenant_id           = "00000000-0000-0000-0000-000000000000"
  tags                = local.tags
}

module "ml_hub" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                          = "mlw-hub-${var.workload}-${var.environment}"
  kind                          = "Hub"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = local.location
  public_network_access_enabled = true
  tags                          = local.tags
  managed_identities            = { system_assigned = true }
  application_insights          = { resource_id = one(azurerm_application_insights.main[*].id) }
  key_vault                     = { resource_id = azurerm_key_vault.main.id }
  storage_account               = { resource_id = azurerm_storage_account.main.id }
  enable_telemetry              = var.enable_avm_telemetry
}
module "ml_project" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                          = "mlw-proj-${var.workload}-${var.environment}"
  kind                          = "Project"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = local.location
  azure_ai_hub                  = { resource_id = module.ml_hub.resource_id }
  public_network_access_enabled = true
  tags                          = local.tags
  managed_identities            = { system_assigned = true }
  enable_telemetry              = var.enable_avm_telemetry
}
