# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                     = "staifoundry${local.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = local.tags
}

resource "azurerm_key_vault" "main" {
  name                = "kv-ai-foundry-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "standard"
  tenant_id           = "00000000-0000-0000-0000-000000000000"
  tags                = local.tags
}

resource "azurerm_resource_group_template_deployment" "ai_foundry_hub" {
  name                = "ai-foundry-hub"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.MachineLearningServices/workspaces"
        apiVersion = "2024-01-01-preview"
        name       = "mlw-hub-${var.workload}-${local.environment}"
        location   = local.location
        tags       = local.tags
        kind       = "Hub"
        identity = {
          type = "SystemAssigned"
        }
        properties = {
          storageAccount      = azurerm_storage_account.main.id
          keyVault            = azurerm_key_vault.main.id
          applicationInsights = azurerm_application_insights.main.id
        }
      },
      {
        type       = "Microsoft.MachineLearningServices/workspaces"
        apiVersion = "2024-01-01-preview"
        name       = "mlw-proj-${var.workload}-${local.environment}"
        location   = local.location
        tags       = local.tags
        kind       = "Project"
        identity = {
          type = "SystemAssigned"
        }
        dependsOn = [
          "[resourceId('Microsoft.MachineLearningServices/workspaces', 'mlw-hub-${var.workload}-${local.environment}')]"
        ]
        properties = {
          hubResourceId = "[resourceId('Microsoft.MachineLearningServices/workspaces', 'mlw-hub-${var.workload}-${local.environment}')]"
        }
      }
    ]
    outputs = {}
  })
}