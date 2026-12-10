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

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_container" "inputs" {
  name                  = "inputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "outputs" {
  name                  = "outputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = "oai-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location              = var.openai_location
  kind                  = "OpenAI"
  sku_name              = "S0"
  custom_subdomain_name = "oai-${var.project_name}-${local.resource_suffix}"
  tags                  = local.common_tags
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  network_acls = {
    default_action = "Allow"
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_cognitive_deployment" "gpt4o" {
  name                 = var.deployment_name
  cognitive_account_id = module.cognitive_openai.resource_id

  model {
    format  = "OpenAI"
    name    = var.model_name
    version = var.model_version
  }

  sku {
    name     = "Standard"
    capacity = var.gpt4o_capacity_tpm
  }
}

module "cognitive_vision" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = "cv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location              = azurerm_resource_group.main.location
  kind                  = "ComputerVision"
  sku_name              = "S1"
  custom_subdomain_name = "cv-${var.project_name}-${local.resource_suffix}"
  tags                  = local.common_tags
  parent_id             = azurerm_resource_group.main.id
  network_acls = {
    default_action = "Allow"
  }
  enable_telemetry = var.enable_avm_telemetry
}

module "cognitive_speech" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name             = "spch-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location         = azurerm_resource_group.main.location
  kind             = "SpeechServices"
  sku_name         = "S0"
  tags             = local.common_tags
  parent_id        = azurerm_resource_group.main.id
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_api_management" "main" {
  name                = "apim-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  publisher_name      = var.apim_publisher_name
  publisher_email     = var.apim_publisher_email
  sku_name            = "${var.apim_sku}_1"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_role_assignment" "apim_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_api_management.main.identity[0].principal_id
}
