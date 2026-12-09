# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group_template_deployment" "arc_sql_policy" {
  name                = "deploy-arc-sql-policy"
  resource_group_name = azurerm_resource_group.rg.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.Authorization/policyAssignments"
        apiVersion = "2022-06-01"
        name       = "arc-sql-assessment-${var.environment}"
        properties = {
          displayName        = "Arc SQL Server - Enable SQL Assessment"
          policyDefinitionId = "/providers/Microsoft.Authorization/policyDefinitions/f91991d1-5383-4c95-8ee5-5ac423dd8bb1"
          parameters         = {}
        }
      }
    ]
  })
}

resource "azurerm_resource_group_template_deployment" "defender_sql" {
  name                = "deploy-defender-sql"
  resource_group_name = azurerm_resource_group.rg.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.Security/serverVulnerabilityAssessments"
        apiVersion = "2020-01-01"
        name       = "default"
        properties = {}
      }
    ]
  })
}

resource "azurerm_storage_account" "assessment" {
  name                            = "st${replace(local.prefix, "-", "")}assess"
  resource_group_name             = azurerm_resource_group.rg.name
  location                        = local.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_storage_container" "results" {
  name                  = "sql-assessment-results"
  storage_account_id    = azurerm_storage_account.assessment.id
  container_access_type = "private"
}

resource "azurerm_key_vault" "kv" {
  rbac_authorization_enabled = false
  name                       = "kv-${local.prefix}"
  location                   = local.location
  resource_group_name        = azurerm_resource_group.rg.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  tags = local.tags
}