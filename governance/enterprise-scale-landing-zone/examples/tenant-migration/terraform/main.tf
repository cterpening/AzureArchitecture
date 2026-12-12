terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id                 = var.subscription
  tenant_id                       = var.expected_tenant
  resource_provider_registrations = "none"
}

variable "subscription" { type = string }
variable "expected_tenant" { type = string }
variable "resource_group" { type = string }
variable "workspace_id" { type = string }
variable "owner_group_id" { type = string }
variable "operator_cidr" {
  type = string
  validation {
    condition     = can(cidrnetmask(var.operator_cidr)) && !endswith(var.operator_cidr, "/0")
    error_message = "Use the pilot operator's IPv4 CIDR."
  }
}
variable "site_name" {
  type = string
  validation {
    condition     = can(regex("^[a-z0-9]{4,18}$", var.site_name))
    error_message = "Use a unique lower-case alphanumeric suffix of 4 to 18 characters."
  }
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "host_workload" {
  type    = bool
  default = true
}
variable "environment" {
  type    = string
  default = "test"
}
variable "data_classification" {
  type    = string
  default = "Internal"
}

data "azurerm_client_config" "current" {}
data "azurerm_resource_group" "site" { name = var.resource_group }

locals {
  tags = {
    Environment        = var.environment
    Workload           = "tenant-migration"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
    ManagedBy          = "Terraform"
  }
  container_id = "${azurerm_storage_account.pilot.id}/blobServices/default/containers/pilot"
  blob_url     = "${azurerm_storage_account.pilot.primary_blob_endpoint}pilot/pilot.json"
  blob_reader  = "/subscriptions/${var.subscription}/providers/Microsoft.Authorization/roleDefinitions/2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"
  contributor  = "/subscriptions/${var.subscription}/providers/Microsoft.Authorization/roleDefinitions/ba92f5b4-2d11-453d-a403-e96b0029c9fe"
}

resource "azurerm_storage_account" "pilot" {
  name                            = "st${var.site_name}"
  resource_group_name             = data.azurerm_resource_group.site.name
  location                        = data.azurerm_resource_group.site.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false
  tags                            = local.tags
  blob_properties {
    versioning_enabled = true
    delete_retention_policy { days = 7 }
  }
  lifecycle {
    precondition {
      condition     = lower(data.azurerm_client_config.current.tenant_id) == lower(var.expected_tenant) && lower(data.azurerm_client_config.current.subscription_id) == lower(var.subscription)
      error_message = "The active identities must belong to the expected pilot tenant and subscription."
    }
  }
}

resource "azurerm_storage_container" "pilot" {
  name                  = "pilot"
  storage_account_id    = azurerm_storage_account.pilot.id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "team" {
  scope              = local.container_id
  principal_id       = var.owner_group_id
  principal_type     = "Group"
  role_definition_id = local.contributor
  depends_on         = [azurerm_storage_container.pilot]
}

resource "azurerm_service_plan" "pilot" {
  count               = var.host_workload ? 1 : 0
  name                = "plan-${var.site_name}"
  resource_group_name = data.azurerm_resource_group.site.name
  location            = data.azurerm_resource_group.site.location
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = local.tags
}

resource "azurerm_linux_web_app" "pilot" {
  count                                          = var.host_workload ? 1 : 0
  name                                           = "app-${var.site_name}"
  resource_group_name                            = data.azurerm_resource_group.site.name
  location                                       = data.azurerm_resource_group.site.location
  service_plan_id                                = azurerm_service_plan.pilot[0].id
  https_only                                     = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  tags                                           = local.tags
  identity { type = "SystemAssigned" }
  app_settings = { PILOT_BLOB_URL = local.blob_url }
  site_config {
    always_on                     = true
    app_command_line              = "python /home/site/wwwroot/app.py"
    ftps_state                    = "Disabled"
    minimum_tls_version           = "1.2"
    ip_restriction_default_action = "Deny"
    scm_use_main_ip_restriction   = true
    application_stack { python_version = "3.12" }
    ip_restriction {
      name       = "PilotOperator"
      priority   = 100
      action     = "Allow"
      ip_address = var.operator_cidr
    }
  }
}

resource "azurerm_role_assignment" "workload" {
  count              = var.host_workload ? 1 : 0
  scope              = local.container_id
  principal_id       = azurerm_linux_web_app.pilot[0].identity[0].principal_id
  principal_type     = "ServicePrincipal"
  role_definition_id = local.blob_reader
  depends_on         = [azurerm_storage_container.pilot]
}

resource "azurerm_monitor_diagnostic_setting" "blobs" {
  name                       = "pilot-logs"
  target_resource_id         = "${azurerm_storage_account.pilot.id}/blobServices/default"
  log_analytics_workspace_id = var.workspace_id
  dynamic "enabled_log" {
    for_each = toset(["StorageRead", "StorageWrite", "StorageDelete"])
    content { category = enabled_log.value }
  }
  depends_on = [azurerm_storage_container.pilot]
}

resource "azurerm_monitor_diagnostic_setting" "app" {
  count                      = var.host_workload ? 1 : 0
  name                       = "pilot-logs"
  target_resource_id         = azurerm_linux_web_app.pilot[0].id
  log_analytics_workspace_id = var.workspace_id
  enabled_log { category = "AppServiceHTTPLogs" }
}

output "pilot" {
  value = {
    tenant        = var.expected_tenant
    subscription  = var.subscription
    resourceGroup = var.resource_group
    containerId   = local.container_id
    blobUrl       = local.blob_url
    ownerGroup    = var.owner_group_id
    appId         = var.host_workload ? azurerm_linux_web_app.pilot[0].id : ""
    appPrincipal  = var.host_workload ? azurerm_linux_web_app.pilot[0].identity[0].principal_id : ""
    endpoint      = var.host_workload ? "https://${azurerm_linux_web_app.pilot[0].default_hostname}/canary" : ""
  }
}
