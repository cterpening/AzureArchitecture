# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventhub_namespace" "main" {
  name                = "evhns-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  capacity            = 1
  tags                = local.common_tags
}

resource "azurerm_eventhub" "purview" {
  name                = "purview-notifications"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 2
  message_retention   = 1
}

module "purview_main" {
  source  = "Azure/avm-res-purview-account/azure"
  version = "0.1.0"

  name               = "pview-${var.project_name}-${local.resource_suffix}"
  location           = azurerm_resource_group.main.location
  tags               = local.common_tags
  managed_identities = { system_assigned = true }
  parent_id          = azurerm_resource_group.main.id
  enable_telemetry   = var.enable_avm_telemetry
}

data "azapi_resource" "purview_main" {
  type                   = "Microsoft.Purview/accounts@2021-12-01"
  resource_id            = module.purview_main.resource_id
  response_export_values = ["identity.principalId", "properties.endpoints"]
}

resource "azurerm_role_assignment" "purview_storage_reader" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = data.azapi_resource.purview_main.output.identity.principalId
}
