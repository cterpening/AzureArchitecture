terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "5.16.0"
    }
  }
}
provider "azurerm" {
  features {}
}
variable "resource_group_name" { type = string }
variable "name" {
  type    = string
  default = "local-avd"
}
variable "location" { type = string }
variable "pilot_group_id" { type = string }
variable "log_analytics_workspace_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({
    Environment        = "Pilot"
    Workload           = "AzureLocalAVD"
    ManagedBy          = "Terraform"
    Owner              = "DesktopOperations"
    CostCenter         = "IT"
    DataClassification = "Confidential"
  }, var.tags)
  executable = "C:\\Program Files\\AvdPilot\\ProfilePad.exe"
}
resource "azurerm_virtual_desktop_host_pool" "local" {
  name                     = "${var.name}-pool"
  resource_group_name      = var.resource_group_name
  location                 = var.location
  type                     = "Pooled"
  load_balancer_type       = "BreadthFirst"
  preferred_app_group_type = "RailApplications"
  maximum_sessions_allowed = 10
  tags                     = local.tags
}
resource "azurerm_virtual_desktop_application_group" "local" {
  name                = "${var.name}-apps"
  resource_group_name = var.resource_group_name
  location            = var.location
  type                = "RemoteApp"
  host_pool_id        = azurerm_virtual_desktop_host_pool.local.id
  friendly_name       = "Azure Local applications"
  tags                = local.tags
}
resource "azurerm_virtual_desktop_application" "pad" {
  name                         = "profile-pad"
  application_group_id         = azurerm_virtual_desktop_application_group.local.id
  friendly_name                = "Profile Pad"
  path                         = local.executable
  icon_path                    = local.executable
  icon_index                   = 0
  command_line_argument_policy = "DoNotAllow"
  show_in_portal               = true
}
resource "azurerm_virtual_desktop_workspace" "local" {
  name                = "${var.name}-workspace"
  resource_group_name = var.resource_group_name
  location            = var.location
  friendly_name       = "Azure Local"
  tags                = local.tags
}
resource "azurerm_virtual_desktop_workspace_application_group_association" "local" {
  workspace_id         = azurerm_virtual_desktop_workspace.local.id
  application_group_id = azurerm_virtual_desktop_application_group.local.id
}
resource "azurerm_role_assignment" "pilot" {
  scope                = azurerm_virtual_desktop_application_group.local.id
  role_definition_name = "Desktop Virtualization User"
  principal_id         = var.pilot_group_id
  principal_type       = "Group"
}
resource "azurerm_user_assigned_identity" "observer" {
  name                = "${var.name}-observer"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = local.tags
}
resource "azurerm_role_assignment" "reader" {
  scope                = azurerm_virtual_desktop_host_pool.local.id
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.observer.principal_id
  principal_type       = "ServicePrincipal"
}
resource "azurerm_monitor_diagnostic_setting" "health" {
  name                       = "broker"
  target_resource_id         = azurerm_virtual_desktop_host_pool.local.id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  dynamic "enabled_log" {
    for_each = toset(["Connection", "Checkpoint", "Management", "Error"])
    content { category = enabled_log.value }
  }
}
output "enrollment" {
  value = {
    poolId      = azurerm_virtual_desktop_host_pool.local.id
    appId       = azurerm_virtual_desktop_application.pad.id
    workspaceId = azurerm_virtual_desktop_workspace.local.id
  }
}
