terraform {
  required_version = ">= 1.11"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 5.16.0"
    }
  }
}
provider "azurerm" {
  features {}
}

variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,12}$", var.name))
    error_message = "Use a short lowercase prefix."
  }
}
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "environment_name" { type = string }
variable "workspace_id" { type = string }
variable "registry" {
  type = object({ id = string, host = string })
}
variable "model" {
  type = object({ account_id = string, subdomain = string, deployment = string })
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*[a-z0-9]$", var.model.subdomain))
    error_message = "Supply the Azure OpenAI custom subdomain label."
  }
}
variable "cosmos_account_name" { type = string }
variable "tenant_id" { type = string }
variable "audiences" {
  type = object({ workflow = string, stockroom = string })
  validation {
    condition     = var.audiences.workflow != var.audiences.stockroom
    error_message = "Use distinct API application IDs."
  }
}
variable "image" {
  type = string
  validation {
    condition     = startswith(var.image, "${var.registry.host}/") && can(regex("@sha256:[0-9a-f]{64}$", var.image))
    error_message = "Supply an image digest from the designated registry."
  }
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "environment" { type = string }

data "azurerm_client_config" "current" {}
data "azurerm_container_app_environment" "pilot" {
  name                = var.environment_name
  resource_group_name = var.resource_group_name
}
locals {
  services = { workflow = "requests", stockroom = "orders" }
  tags = {
    Environment        = var.environment
    Workload           = "stock-requests"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
  account_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${var.resource_group_name}/providers/Microsoft.DocumentDB/databaseAccounts/${var.cosmos_account_name}"
}
resource "azurerm_cosmosdb_sql_database" "pilot" {
  name                = "${var.name}-pilot"
  resource_group_name = var.resource_group_name
  account_name        = var.cosmos_account_name
}
resource "azurerm_cosmosdb_sql_container" "ledger" {
  for_each            = local.services
  name                = each.value
  resource_group_name = var.resource_group_name
  account_name        = var.cosmos_account_name
  database_name       = azurerm_cosmosdb_sql_database.pilot.name
  partition_key_paths = ["/requestId"]
}
resource "azurerm_user_assigned_identity" "service" {
  for_each            = local.services
  name                = "${var.name}-${each.key}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = local.tags
}
resource "azurerm_cosmosdb_sql_role_assignment" "ledger" {
  for_each            = local.services
  resource_group_name = var.resource_group_name
  account_name        = var.cosmos_account_name
  principal_id        = azurerm_user_assigned_identity.service[each.key].principal_id
  role_definition_id  = "${local.account_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  scope               = "${local.account_id}/dbs/${azurerm_cosmosdb_sql_database.pilot.name}/colls/${azurerm_cosmosdb_sql_container.ledger[each.key].name}"
}
resource "azurerm_role_assignment" "registry" {
  for_each             = local.services
  scope                = var.registry.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.service[each.key].principal_id
}
resource "azurerm_role_assignment" "model" {
  scope                = var.model.account_id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = azurerm_user_assigned_identity.service["workflow"].principal_id
}
resource "azurerm_container_app" "service" {
  for_each                     = local.services
  name                         = "${var.name}-${each.key}"
  resource_group_name          = var.resource_group_name
  container_app_environment_id = data.azurerm_container_app_environment.pilot.id
  revision_mode                = "Single"
  tags                         = local.tags
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.service[each.key].id]
  }
  registry {
    server   = var.registry.host
    identity = azurerm_user_assigned_identity.service[each.key].id
  }
  ingress {
    external_enabled = false
    target_port      = 8080
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }
  template {
    min_replicas = 1
    max_replicas = 3
    container {
      name   = each.key
      image  = var.image
      cpu    = 0.5
      memory = "1Gi"
      dynamic "env" {
        for_each = merge({
          SERVICE          = each.key
          AZURE_CLIENT_ID  = azurerm_user_assigned_identity.service[each.key].client_id
          COSMOS_ENDPOINT  = "https://${var.cosmos_account_name}.documents.azure.com:443/"
          COSMOS_DATABASE  = azurerm_cosmosdb_sql_database.pilot.name
          COSMOS_CONTAINER = each.value
          TENANT_ID        = var.tenant_id
          AUDIENCE         = var.audiences[each.key]
          }, each.key == "workflow" ? {
          MODEL_BASE_URL   = "https://${var.model.subdomain}.openai.azure.com/openai/v1/"
          MODEL_DEPLOYMENT = var.model.deployment
          STOCKROOM_URL    = "https://${var.name}-stockroom.internal.${data.azurerm_container_app_environment.pilot.default_domain}"
          STOCKROOM_SCOPE  = "api://${var.audiences.stockroom}/.default"
        } : { COORDINATOR_PRINCIPAL_ID = azurerm_user_assigned_identity.service["workflow"].principal_id })
        content {
          name  = env.key
          value = env.value
        }
      }
      readiness_probe {
        transport = "HTTP"
        port      = 8080
        path      = "/health"
      }
    }
  }
  depends_on = [azurerm_role_assignment.registry, azurerm_cosmosdb_sql_role_assignment.ledger, azurerm_role_assignment.model]
}
resource "azurerm_monitor_diagnostic_setting" "cosmos" {
  name                           = "${var.name}-request-log"
  target_resource_id             = local.account_id
  log_analytics_workspace_id     = var.workspace_id
  log_analytics_destination_type = "Dedicated"
  enabled_log { category = "DataPlaneRequests" }
}
output "workflow_app" { value = azurerm_container_app.service["workflow"].name }
output "coordinator_principal" { value = azurerm_user_assigned_identity.service["workflow"].principal_id }
