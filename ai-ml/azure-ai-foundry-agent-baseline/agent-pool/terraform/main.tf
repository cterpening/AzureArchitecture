terraform {
  required_version = ">= 1.11"
  required_providers {
    azapi = { source = "Azure/azapi", version = "= 2.14.0" }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 5.16.0"
    }
  }
}
provider "azurerm" {
  features {}
}

variable "resource_group_name" { type = string }
variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,29}$", var.name))
    error_message = "Use a short lowercase workload name."
  }
}
variable "location" { type = string }
variable "cluster_name" { type = string }
variable "search_name" { type = string }
variable "model_account_name" { type = string }
variable "cosmos_account_name" { type = string }
variable "workspace_id" { type = string }
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "environment" { type = string }

data "azurerm_client_config" "current" {}
data "azapi_resource" "cluster" {
  type                   = "Microsoft.ContainerService/managedClusters@2024-10-01"
  resource_id            = "${local.prefix}/Microsoft.ContainerService/managedClusters/${var.cluster_name}"
  response_export_values = ["properties.apiServerAccessProfile.enablePrivateCluster", "properties.securityProfile.workloadIdentity.enabled", "properties.oidcIssuerProfile"]
  lifecycle {
    postcondition {
      condition     = try(self.output.properties.apiServerAccessProfile.enablePrivateCluster && self.output.properties.securityProfile.workloadIdentity.enabled && self.output.properties.oidcIssuerProfile.enabled && startswith(self.output.properties.oidcIssuerProfile.issuerURL, "https://"), false)
      error_message = "Enable private AKS, OIDC and workload identity on the factory cluster."
    }
  }
}

locals {
  prefix     = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${var.resource_group_name}/providers"
  account_id = "${local.prefix}/Microsoft.DocumentDB/databaseAccounts/${var.cosmos_account_name}"
  tags = {
    Environment        = var.environment
    Workload           = "agent-pool"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
}
resource "azurerm_user_assigned_identity" "factory" {
  name                = "${var.name}-factory"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags
}
resource "azurerm_federated_identity_credential" "factory" {
  name                      = "factory"
  user_assigned_identity_id = azurerm_user_assigned_identity.factory.id
  issuer                    = data.azapi_resource.cluster.output.properties.oidcIssuerProfile.issuerURL
  subject                   = "system:serviceaccount:agent-pool:factory"
  audience                  = ["api://AzureADTokenExchange"]
}
resource "azurerm_role_assignment" "search" {
  scope                = "${local.prefix}/Microsoft.Search/searchServices/${var.search_name}"
  role_definition_name = "Search Index Data Reader"
  principal_id         = azurerm_user_assigned_identity.factory.principal_id
}
resource "azurerm_role_assignment" "model" {
  scope                = "${local.prefix}/Microsoft.CognitiveServices/accounts/${var.model_account_name}"
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = azurerm_user_assigned_identity.factory.principal_id
}
resource "azurerm_cosmosdb_sql_database" "pool" {
  name                = "${var.name}-pool"
  resource_group_name = var.resource_group_name
  account_name        = var.cosmos_account_name
}
resource "azurerm_cosmosdb_sql_container" "history" {
  name                = "conversations"
  resource_group_name = var.resource_group_name
  account_name        = var.cosmos_account_name
  database_name       = azurerm_cosmosdb_sql_database.pool.name
  partition_key_paths = ["/conversation"]
  default_ttl         = 3600
}
resource "azurerm_cosmosdb_sql_role_assignment" "history" {
  resource_group_name = var.resource_group_name
  account_name        = var.cosmos_account_name
  principal_id        = azurerm_user_assigned_identity.factory.principal_id
  role_definition_id  = "${local.account_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  scope               = "${local.account_id}/dbs/${azurerm_cosmosdb_sql_database.pool.name}/colls/${azurerm_cosmosdb_sql_container.history.name}"
}
resource "azurerm_monitor_diagnostic_setting" "history" {
  name                           = "${var.name}-data"
  target_resource_id             = local.account_id
  log_analytics_workspace_id     = var.workspace_id
  log_analytics_destination_type = "Dedicated"
  enabled_log { category = "DataPlaneRequests" }
}
output "factory_client_id" { value = azurerm_user_assigned_identity.factory.client_id }
output "database" { value = azurerm_cosmosdb_sql_database.pool.name }
