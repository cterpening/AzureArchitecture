# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                            = "stfilesync${var.environment}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  public_network_access           = try(local.access_baseline.public_network_access, null)
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags

  dynamic "azure_files_authentication" {
    for_each = var.ad_ds[*]
    content {
      directory_type                 = "AD"
      default_share_level_permission = "None"
      active_directory {
        domain_name         = azure_files_authentication.value.domain_name
        netbios_domain_name = azure_files_authentication.value.netbios_domain_name
        forest_name         = azure_files_authentication.value.forest_name
        domain_guid         = azure_files_authentication.value.domain_guid
        domain_sid          = azure_files_authentication.value.domain_sid
        storage_sid         = azure_files_authentication.value.storage_sid
      }
    }
  }

  dynamic "network_rules" {
    for_each = local.access_baseline[*]
    content {
      default_action             = local.restrict_public_access ? "Deny" : network_rules.value.default_action
      bypass                     = length(network_rules.value.bypass) == 0 ? ["None"] : network_rules.value.bypass
      ip_rules                   = local.restrict_public_access ? [] : network_rules.value.ip_rules
      virtual_network_subnet_ids = local.restrict_public_access ? [] : network_rules.value.subnet_ids
      dynamic "private_link_access" {
        for_each = network_rules.value.resource_access_rules
        content {
          endpoint_resource_id = private_link_access.value.resource_id
          endpoint_tenant_id   = private_link_access.value.tenant_id
        }
      }
    }
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_share" "main" {
  name               = "share-sync"
  storage_account_id = azurerm_storage_account.main.id
  quota              = 50
}

resource "azurerm_storage_sync" "main" {
  name                    = "storagesync-${var.environment}"
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  incoming_traffic_policy = local.restrict_public_access ? "AllowVirtualNetworksOnly" : try(local.access_baseline.incoming_traffic_policy, "AllowAllTraffic")
  tags                    = local.tags
}

resource "azurerm_storage_sync_group" "main" {
  name            = "sync-group-main"
  storage_sync_id = azurerm_storage_sync.main.id
}

resource "azurerm_storage_sync_cloud_endpoint" "main" {
  name                  = "cloud-endpoint"
  storage_sync_group_id = azurerm_storage_sync_group.main.id
  file_share_name       = azurerm_storage_share.main.name
  storage_account_id    = azurerm_storage_account.main.id
}
