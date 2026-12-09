# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_eventhub_namespace" "main" {
  name                = "evhns-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "Standard"
  capacity            = 2
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventhub" "main" {
  name              = "evh-realtime"
  namespace_id      = azurerm_eventhub_namespace.main.id
  partition_count   = 4
  message_retention = 1
}

resource "azurerm_storage_account" "main" {
  name                            = "stfabric${var.environment}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  account_kind                    = "StorageV2"
  is_hns_enabled                  = true
  tags                            = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_data_lake_gen2_filesystem" "main" {
  name               = "onelake"
  storage_account_id = azurerm_storage_account.main.id
}

resource "azurerm_resource_group_template_deployment" "fabric_capacity" {
  name                = "fabric-capacity-deploy"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.Fabric/capacities"
        apiVersion = "2023-11-01"
        name       = local.fabric_name
        location   = local.location
        sku = {
          name = "F2"
          tier = "Fabric"
        }
        properties = {
          administration = {
            members = var.capacity_administrators
          }
        }
        tags = local.tags
      }
    ]
    outputs = {
      fabricCapacityId = {
        type  = "string"
        value = "[resourceId('Microsoft.Fabric/capacities', '${local.fabric_name}')]"
      }
    }
  })
}