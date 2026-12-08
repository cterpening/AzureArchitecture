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
  name                            = "st${var.project_name}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_storage_container" "shared_data" {
  name                  = "shared-data"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_data_share_account" "main" {
  name                = "dsa-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  identity {
    type = "SystemAssigned"
  }

  tags = { for key, value in local.common_tags : lower(key) => value }
}

resource "azurerm_data_share" "main" {
  name       = "${var.project_name}-share"
  account_id = azurerm_data_share_account.main.id
  kind       = "CopyBased"
  terms      = "Data shared under NDA"

  snapshot_schedule {
    name       = "daily-snapshot"
    recurrence = "Day"
    start_time = "${formatdate("YYYY-MM-DD", timestamp())}T06:00:00Z"
  }
}

resource "azurerm_role_assignment" "datashare_storage_reader" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_data_share_account.main.identity[0].principal_id
}