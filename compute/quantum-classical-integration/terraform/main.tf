terraform {
  required_version = ">= 1.9.0, < 2.0.0"
  required_providers {
    azapi   = { source = "Azure/azapi", version = "~> 1.15.0" }
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.58.0" }
  }
}

provider "azurerm" {
  features {}
}
provider "azapi" {}

locals {
  name = "${var.project_name}-${var.environment}"
  tags = {
    Workload           = var.project_name
    Environment        = var.environment
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
  storage_roles = toset(["Storage Account Contributor", "Storage Blob Data Contributor"])
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${local.name}"
  location = var.location
  tags     = local.tags
}

resource "azapi_resource" "storage" {
  type      = "Microsoft.Storage/storageAccounts@2023-05-01"
  name      = var.storage_account_name
  parent_id = azurerm_resource_group.this.id
  location  = var.location
  tags      = local.tags
  body = jsonencode({
    kind = "StorageV2"
    sku  = { name = "Standard_LRS" }
    properties = {
      supportsHttpsTrafficOnly = true
      minimumTlsVersion        = "TLS1_2"
      allowSharedKeyAccess     = false
      allowBlobPublicAccess    = false
      publicNetworkAccess      = "Enabled"
    }
  })
}

resource "azapi_resource" "workspace" {
  type      = "Microsoft.Quantum/workspaces@2026-06-15-preview"
  name      = "qw-${local.name}"
  parent_id = azurerm_resource_group.this.id
  location  = var.location
  tags      = local.tags
  identity {
    type = "SystemAssigned"
  }
  # The pinned provider's bundled schema predates this Quantum preview API.
  schema_validation_enabled = false
  response_export_values    = ["identity.principalId"]
  body = jsonencode({
    properties = {
      workspaceKind  = "V1"
      apiKeyEnabled  = false
      storageAccount = azapi_resource.storage.id
      providers      = [{ providerId = "ionq", providerSku = var.provider_sku }]
    }
  })
}

resource "azurerm_role_assignment" "workspace_storage" {
  for_each                         = local.storage_roles
  scope                            = azapi_resource.storage.id
  role_definition_name             = each.key
  principal_id                     = jsondecode(azapi_resource.workspace.output).identity.principalId
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

resource "azurerm_role_assignment" "submitter" {
  count                = var.submitter_group_id == "" ? 0 : 1
  scope                = azapi_resource.workspace.id
  role_definition_name = "Quantum Workspace Data Contributor"
  principal_id         = var.submitter_group_id
  principal_type       = "Group"
}

resource "azurerm_log_analytics_workspace" "this" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "law-${local.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "blobs" {
  count                          = var.enable_monitoring ? 1 : 0
  name                           = "quantum-job-storage"
  target_resource_id             = "${azapi_resource.storage.id}/blobServices/default"
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.this[0].id
  log_analytics_destination_type = "Dedicated"

  dynamic "enabled_log" {
    for_each = toset(["StorageRead", "StorageWrite", "StorageDelete"])
    content {
      category = enabled_log.value
    }
  }
}

output "workspace_id" {
  value = azapi_resource.workspace.id
}
output "workspace_location" {
  value = var.location
}
