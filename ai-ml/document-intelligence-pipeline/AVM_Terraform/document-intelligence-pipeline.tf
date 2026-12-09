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
  tags     = merge(local.common_tags, var.tags)
}

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = merge(local.common_tags, var.tags)

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_container" "documents" {
  name                  = "documents"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "results" {
  name                  = "results"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

module "cognitive_doc_intelligence" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = "docintel-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location              = azurerm_resource_group.main.location
  kind                  = "FormRecognizer"
  sku_name              = "S0"
  custom_subdomain_name = "docintel-${var.project_name}-${var.environment}-${local.resource_suffix}"
  tags                  = merge(local.common_tags, var.tags)
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  enable_telemetry      = var.enable_avm_telemetry
}

module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = "oai-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location              = var.openai_location
  kind                  = "OpenAI"
  sku_name              = "S0"
  custom_subdomain_name = "oai-${var.project_name}-${var.environment}-${local.resource_suffix}"
  tags                  = merge(local.common_tags, var.tags)
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  network_acls = {
    default_action = "Allow"
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_cognitive_deployment" "gpt4o" {
  name                 = "gpt-4o"
  cognitive_account_id = module.cognitive_openai.resource_id

  model {
    format  = "OpenAI"
    name    = "gpt-4o"
    version = "2024-11-20"
  }

  sku {
    name     = "Standard"
    capacity = 30
  }
}

module "search_main" {
  source  = "Azure/avm-res-search-searchservice/azurerm"
  version = "0.4.0"

  name                = "srch-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "standard"
  replica_count       = 1
  partition_count     = 1
  tags                = merge(local.common_tags, var.tags)
  managed_identities  = { system_assigned = true }
  enable_telemetry    = var.enable_avm_telemetry
}

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "standard"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = merge(local.common_tags, var.tags)
}

resource "azurerm_role_assignment" "deployer_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "search_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = nonsensitive(module.search_main.resource.identity[0].principal_id)
}

resource "azurerm_role_assignment" "docintel_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = module.cognitive_doc_intelligence.system_assigned_mi_principal_id
}
