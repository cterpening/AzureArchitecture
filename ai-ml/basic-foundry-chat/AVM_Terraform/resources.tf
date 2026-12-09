data "azurerm_client_config" "current" {}

locals {
  tags = merge({
    Environment        = "dev"
    Workload           = "foundry-basic-chat"
    ManagedBy          = "Terraform"
    Owner              = "ai-platform"
    CostCenter         = "development"
    DataClassification = "Internal"
  }, var.tags)
  project_endpoint = "https://${var.prefix}ai.services.ai.azure.com/api/projects/chat"
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.prefix}-chat"
  location = var.location
  tags     = local.tags
}

module "cognitive_foundry" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                     = "${var.prefix}ai"
  location                 = var.location
  kind                     = "AIServices"
  sku_name                 = "S0"
  custom_subdomain_name    = "${var.prefix}ai"
  local_auth_enabled       = false
  tags                     = local.tags
  parent_id                = azurerm_resource_group.main.id
  allow_project_management = true
  managed_identities       = { system_assigned = true }
  enable_telemetry         = var.enable_avm_telemetry
}

resource "azurerm_cognitive_account_project" "chat" {
  name                 = "chat"
  cognitive_account_id = module.cognitive_foundry.resource_id
  location             = var.location
  display_name         = "Basic grounded chat"
  tags                 = local.tags
  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_cognitive_deployment" "model" {
  name                   = "chat-model"
  cognitive_account_id   = module.cognitive_foundry.resource_id
  version_upgrade_option = "NoAutoUpgrade"
  model {
    format  = "OpenAI"
    name    = var.model.name
    version = var.model.version
  }
  sku {
    name     = var.model.sku
    capacity = var.model.capacity
  }
  depends_on = [azurerm_cognitive_account_project.chat]
}

resource "azurerm_container_registry" "images" {
  name                = "${var.prefix}acr"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.tags
}

module "search_knowledge" {
  source  = "Azure/avm-res-search-searchservice/azurerm"
  version = "0.4.0"

  name                         = "${var.prefix}-knowledge"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = var.location
  sku                          = "basic"
  replica_count                = 1
  partition_count              = 1
  local_authentication_enabled = false
  tags                         = local.tags
  enable_telemetry             = var.enable_avm_telemetry
}

resource "azurerm_user_assigned_identity" "ui" {
  name                = "${var.prefix}-ui"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}

resource "azurerm_role_assignment" "project_pull" {
  scope                = azurerm_container_registry.images.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_cognitive_account_project.chat.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "ui_pull" {
  scope                = azurerm_container_registry.images.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.ui.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "invoke" {
  scope              = azurerm_cognitive_account_project.chat.id
  role_definition_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/53ca6127-db72-4b80-b1b0-d745d6d5456d"
  principal_id       = azurerm_user_assigned_identity.ui.principal_id
  principal_type     = "ServicePrincipal"
}

resource "azurerm_role_assignment" "search_reader" {
  count                = var.agent_principal_id == "" ? 0 : 1
  scope                = module.search_knowledge.resource_id
  role_definition_name = "Search Index Data Reader"
  principal_id         = var.agent_principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_log_analytics_workspace" "logs" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "${var.prefix}-logs"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "foundry" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "audit"
  target_resource_id         = module.cognitive_foundry.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.logs[0].id
  enabled_log {
    category = "Audit"
  }
}

output "project_endpoint" {
  value = local.project_endpoint
}
output "registry" {
  value = azurerm_container_registry.images.name
}
output "search_endpoint" {
  value = "https://${nonsensitive(module.search_knowledge.resource.name)}.search.windows.net"
}
output "ui_principal_id" {
  value = azurerm_user_assigned_identity.ui.principal_id
}
