terraform {
  required_version = ">= 1.11"
  required_providers {
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}
provider "azapi" {}
provider "azurerm" {
  features {}
}
variable "workspace_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourcegroups/[^/]+/providers/microsoft.operationalinsights/workspaces/[^/]+$", var.workspace_id))
    error_message = "Supply the Sentinel workspace ARM ID."
  }
}
variable "portal" {
  type    = string
  default = "defender-portal"
  validation {
    condition     = contains(["defender-portal", "azure-portal"], var.portal)
    error_message = "Select the portal that manages the XDR connection."
  }
}
variable "install_xdr" {
  type    = bool
  default = false
  validation {
    condition     = !var.install_xdr || var.portal == "azure-portal"
    error_message = "The Defender portal manages its XDR connector."
  }
}
variable "cloud_subscription_id" {
  type    = string
  default = null
  validation {
    condition     = var.cloud_subscription_id == null || can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.cloud_subscription_id))
    error_message = "Supply an approved subscription GUID or omit the Azure connector."
  }
}
variable "analyst_group_id" { type = string }
data "azurerm_client_config" "current" {}
locals {
  tenant     = data.azurerm_client_config.current.tenant_id
  definition = file("${path.module}/../membership.kql")
}
resource "azapi_resource" "xdr" {
  count     = var.install_xdr ? 1 : 0
  type      = "Microsoft.SecurityInsights/dataConnectors@2025-10-01-preview"
  name      = uuidv5("url", "${lower(var.workspace_id)}/${local.tenant}/xdr-incidents")
  parent_id = var.workspace_id
  body      = { kind = "MicrosoftThreatProtection", properties = { tenantId = local.tenant, dataTypes = { incidents = { state = "Enabled" } } } }
}
resource "azapi_resource" "cloud" {
  count     = var.cloud_subscription_id == null ? 0 : 1
  type      = "Microsoft.SecurityInsights/dataConnectors@2024-03-01"
  name      = uuidv5("url", "${lower(var.workspace_id)}/${var.cloud_subscription_id}/cloud-alerts")
  parent_id = var.workspace_id
  body      = { kind = "AzureSecurityCenter", properties = { subscriptionId = var.cloud_subscription_id, dataTypes = { alerts = { state = "Enabled" } } } }
}
resource "azapi_resource" "membership" {
  type      = "Microsoft.OperationalInsights/workspaces/savedSearches@2020-08-01"
  name      = "xdr-case-membership"
  parent_id = var.workspace_id
  body = { properties = {
    category           = "Defender XDR", displayName = "Case membership by provider incident ID", functionAlias = "XdrCaseMembership",
    functionParameters = "CaseNumber:string", version = 2,
    query              = replace(local.definition, "let incidentId = '__INCIDENT__';", "let incidentId = CaseNumber;")
  } }
}
resource "azurerm_role_assignment" "analyst" {
  scope                = var.workspace_id
  principal_id         = var.analyst_group_id
  principal_type       = "Group"
  role_definition_name = "Log Analytics Reader"
}
output "saved_function" { value = azapi_resource.membership.name }
