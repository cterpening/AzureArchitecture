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
variable "regions" {
  description = "Existing dedicated resource group and endpoint subnet per region. Storage names must be globally unique."
  type = map(object({
    resourceGroup  = string
    location       = string
    subnetId       = string
    storageAccount = string
  }))
  validation {
    condition = (
      toset(keys(var.regions)) == toset(["primary", "secondary"]) &&
      length(distinct([for r in var.regions : lower(r.location)])) == 2 &&
      length(distinct([for r in var.regions : lower(r.resourceGroup)])) == 2
    )
    error_message = "Provide primary and secondary entries in distinct Azure regions and resource groups."
  }
}
variable "desktop_group_id" { type = string }
variable "private_file_zone_id" { type = string }
variable "domain_name" { type = string }
variable "domain_guid" { type = string }

resource "azurerm_virtual_desktop_host_pool" "regional" {
  for_each                 = var.regions
  name                     = "hp-avd-${each.key}"
  resource_group_name      = each.value.resourceGroup
  location                 = each.value.location
  tags                     = local.tags
  type                     = "Pooled"
  load_balancer_type       = "BreadthFirst"
  maximum_sessions_allowed = 10
  preferred_app_group_type = "Desktop"
}
resource "azurerm_virtual_desktop_application_group" "regional" {
  for_each            = var.regions
  name                = "dag-avd-${each.key}"
  resource_group_name = each.value.resourceGroup
  location            = each.value.location
  tags                = local.tags
  type                = "Desktop"
  host_pool_id        = azurerm_virtual_desktop_host_pool.regional[each.key].id
  friendly_name       = "Recovery desktop"
}
resource "azurerm_virtual_desktop_workspace" "regional" {
  for_each            = var.regions
  name                = "ws-avd-${each.key}"
  resource_group_name = each.value.resourceGroup
  location            = each.value.location
  tags                = local.tags
  friendly_name       = "Desktop ${each.key}"
}
resource "azurerm_virtual_desktop_workspace_application_group_association" "regional" {
  for_each             = var.regions
  workspace_id         = azurerm_virtual_desktop_workspace.regional[each.key].id
  application_group_id = azurerm_virtual_desktop_application_group.regional[each.key].id
}
resource "azurerm_storage_account" "profile" {
  for_each                        = var.regions
  name                            = each.value.storageAccount
  resource_group_name             = each.value.resourceGroup
  location                        = each.value.location
  tags                            = local.tags
  account_tier                    = "Premium"
  account_kind                    = "FileStorage"
  account_replication_type        = "LRS"
  public_network_access           = "Disabled"
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  azure_files_authentication {
    directory_type = "AADKERB"
    active_directory {
      domain_name = var.domain_name
      domain_guid = var.domain_guid
    }
  }
}
resource "azurerm_storage_share" "profiles" {
  for_each           = var.regions
  name               = "profiles"
  storage_account_id = azurerm_storage_account.profile[each.key].id
  quota              = 100
  enabled_protocol   = "SMB"
}
resource "azurerm_role_assignment" "profiles" {
  for_each             = var.regions
  scope                = azurerm_storage_share.profiles[each.key].id
  principal_id         = var.desktop_group_id
  principal_type       = "Group"
  role_definition_name = "Storage File Data SMB Share Contributor"
}
resource "azurerm_private_endpoint" "profiles" {
  for_each            = var.regions
  name                = "pe-profiles-${each.key}"
  resource_group_name = each.value.resourceGroup
  location            = each.value.location
  tags                = local.tags
  subnet_id           = each.value.subnetId
  private_service_connection {
    name                           = "profiles"
    private_connection_resource_id = azurerm_storage_account.profile[each.key].id
    subresource_names              = ["file"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [var.private_file_zone_id]
  }
}
output "drill" {
  value = merge({ groupId = var.desktop_group_id }, { for slot, r in var.regions : slot => {
    pool      = azurerm_virtual_desktop_host_pool.regional[slot].id
    app       = azurerm_virtual_desktop_application_group.regional[slot].id
    workspace = azurerm_virtual_desktop_workspace.regional[slot].id
    share     = "\\\\${azurerm_storage_account.profile[slot].primary_file_host}\\profiles"
  } })
}
