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

resource "azurerm_healthcare_workspace" "main" {
  name                = local.resource_names["workspace"]
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_healthcare_fhir_service" "main" {
  name                                      = local.resource_names["fhir"]
  resource_group_name                       = azurerm_resource_group.main.name
  location                                  = azurerm_resource_group.main.location
  workspace_id                              = azurerm_healthcare_workspace.main.id
  configuration_export_storage_account_name = azurerm_storage_account.fhir_export.name
  kind                                      = "fhir-R4"
  tags                                      = local.common_tags

  authentication {
    authority = "https://login.microsoftonline.com/${data.azurerm_client_config.current.tenant_id}"
    audience  = local.fhir_url
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_healthcare_dicom_service" "main" {
  name         = local.resource_names["dicom"]
  workspace_id = azurerm_healthcare_workspace.main.id
  location     = azurerm_resource_group.main.location
  tags         = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_account" "fhir_export" {
  name                            = local.resource_names["storage"]
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  min_tls_version                 = "TLS1_2"
  tags                            = local.common_tags
}

resource "azurerm_storage_container" "fhir_export" {
  name                  = "fhir-exports"
  storage_account_id    = azurerm_storage_account.fhir_export.id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "fhir_storage_contributor" {
  scope                = azurerm_storage_account.fhir_export.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_healthcare_fhir_service.main.identity[0].principal_id
}

resource "azurerm_key_vault" "main" {
  name                       = local.resource_names["vault"]
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "premium"
  purge_protection_enabled   = true
  rbac_authorization_enabled = true
  tags                       = local.common_tags
}