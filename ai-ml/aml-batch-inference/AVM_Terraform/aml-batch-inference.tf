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
  name     = local.rg_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = true
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_storage_container" "inputs" {
  name                  = "batch-inputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "outputs" {
  name                  = "batch-outputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "models" {
  name                  = "models"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.acr_sku
  admin_enabled       = false
  tags                = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                       = local.kv_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 7
  tags                       = local.common_tags
}

module "ml_main" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                          = local.aml_name
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  tags                          = local.common_tags
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
  application_insights          = { resource_id = azurerm_application_insights.main.id }
  key_vault                     = { resource_id = azurerm_key_vault.main.id }
  storage_account               = { resource_id = azurerm_storage_account.main.id }
  container_registry            = { resource_id = azurerm_container_registry.main.id }
  enable_telemetry              = var.enable_avm_telemetry
}

resource "azurerm_machine_learning_compute_cluster" "batch" {
  name                          = local.compute_name
  machine_learning_workspace_id = module.ml_main.resource_id
  location                      = azurerm_resource_group.main.location
  vm_priority                   = "Dedicated"
  vm_size                       = var.compute_cluster_vm_size

  scale_settings {
    min_node_count                       = var.compute_cluster_min_nodes
    max_node_count                       = var.compute_cluster_max_nodes
    scale_down_nodes_after_idle_duration = "PT15M"
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_role_assignment" "aml_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = module.ml_main.system_assigned_mi_principal_id
}

resource "azurerm_role_assignment" "aml_acr" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = module.ml_main.system_assigned_mi_principal_id
}
