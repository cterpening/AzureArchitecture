# Azure Migrate — Migration project infrastructure
# azurerm_migrate_project does not exist in 3.x — use ARM template deployment

resource "azurerm_log_analytics_workspace" "this" {
  name                = local.log_workspace_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_storage_account" "this" {
  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_resource_group_template_deployment" "migrate_project" {
  name                = "migrate-project-deployment"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.Migrate/migrateProjects"
        apiVersion = "2023-01-01"
        name       = local.migrate_project_name
        location   = local.location
        properties = {
          publicNetworkAccess     = "Enabled"
          utilityStorageAccountId = azurerm_storage_account.this.id
        }
      },
      {
        type       = "Microsoft.Resources/tags"
        apiVersion = "2021-04-01"
        name       = "default"
        scope      = "[resourceId('Microsoft.Migrate/migrateProjects', '${local.migrate_project_name}')]"
        dependsOn  = ["[resourceId('Microsoft.Migrate/migrateProjects', '${local.migrate_project_name}')]"]
        properties = { tags = merge(var.additional_project_tags, local.tags) }
      }
    ]
    outputs = {
      migrateProjectId = {
        type  = "string"
        value = "[resourceId('Microsoft.Migrate/migrateProjects', '${local.migrate_project_name}')]"
      }
    }
  })
}
