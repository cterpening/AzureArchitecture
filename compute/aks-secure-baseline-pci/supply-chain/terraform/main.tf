terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "registry_prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{4,27}$", var.registry_prefix))
    error_message = "Select a globally unique 5-28 character lowercase alphanumeric prefix."
  }
}
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "endpoint_subnet_id" { type = string }
variable "registry_dns_zone_id" { type = string }
variable "workspace_id" { type = string }
variable "kubelet_principal_id" { type = string }
variable "federation" {
  description = "Exact issuer and subject from each Azure DevOps workload identity federation service connection."
  type        = map(object({ issuer = string, subject = string }))
  validation {
    condition     = toset(keys(var.federation)) == toset(["build", "promote"]) && length(distinct([for f in var.federation : "${f.issuer}|${f.subject}"])) == 2
    error_message = "Provide distinct build and promote workload identity federation subjects."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  registries = toset(["quarantine", "approved"])
  tags = merge({
    Environment = "dev", Workload = "aks-supply-chain", ManagedBy = "Terraform"
    Owner       = "platform-team", CostCenter = "unassigned", DataClassification = "Internal"
  }, var.tags)
}
resource "azurerm_container_registry" "stage" {
  for_each                      = local.registries
  name                          = "${var.registry_prefix}${each.key}"
  resource_group_name           = var.resource_group_name
  location                      = var.location
  sku                           = "Premium"
  role_assignment_mode          = "LegacyRegistryPermissions"
  admin_enabled                 = false
  public_network_access_enabled = false
  network_rule_bypass_option    = "None"
  tags                          = local.tags
}
resource "azurerm_private_endpoint" "stage" {
  for_each            = azurerm_container_registry.stage
  name                = "pe-${each.value.name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.endpoint_subnet_id
  tags                = local.tags
  private_service_connection {
    name                           = "registry"
    private_connection_resource_id = each.value.id
    is_manual_connection           = false
    subresource_names              = ["registry"]
  }
  private_dns_zone_group {
    name                 = "registry"
    private_dns_zone_ids = [var.registry_dns_zone_id]
  }
}
resource "azurerm_monitor_diagnostic_setting" "audit" {
  for_each                   = azurerm_container_registry.stage
  name                       = "registry-audit"
  target_resource_id         = each.value.id
  log_analytics_workspace_id = var.workspace_id
  enabled_log { category = "ContainerRegistryLoginEvents" }
  enabled_log { category = "ContainerRegistryRepositoryEvents" }
}
resource "azurerm_user_assigned_identity" "pipeline" {
  for_each            = var.federation
  name                = "id-${var.registry_prefix}-${each.key}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags
}
resource "azurerm_federated_identity_credential" "pipeline" {
  for_each                  = var.federation
  name                      = "azure-devops"
  user_assigned_identity_id = azurerm_user_assigned_identity.pipeline[each.key].id
  issuer                    = each.value.issuer
  subject                   = each.value.subject
  audience                  = ["api://AzureADTokenExchange"]
}
locals {
  grants = {
    submit  = { stage = "quarantine", role = "AcrPush", principal = azurerm_user_assigned_identity.pipeline["build"].principal_id }
    scan    = { stage = "quarantine", role = "AcrPull", principal = azurerm_user_assigned_identity.pipeline["promote"].principal_id }
    release = { stage = "approved", role = "AcrPush", principal = azurerm_user_assigned_identity.pipeline["promote"].principal_id }
    run     = { stage = "approved", role = "AcrPull", principal = var.kubelet_principal_id }
  }
}
resource "azurerm_role_assignment" "stage" {
  for_each                         = local.grants
  scope                            = azurerm_container_registry.stage[each.value.stage].id
  role_definition_name             = each.value.role
  principal_id                     = each.value.principal
  skip_service_principal_aad_check = true
}
output "approved_registry" { value = azurerm_container_registry.stage["approved"].login_server }
output "quarantine_registry" { value = azurerm_container_registry.stage["quarantine"].login_server }
output "promoter_principal" { value = azurerm_user_assigned_identity.pipeline["promote"].principal_id }
output "service_connection_client_ids" { value = { for name, identity in azurerm_user_assigned_identity.pipeline : name => identity.client_id } }
