variable "cdc_capture" {
  description = "Optional Event Hubs capture namespace name and Entra object ID of the Synapse Spark job's managed identity."
  type = object({
    namespace = string, job_principal_id = string, producer_principal_id = string, public_ingress = optional(bool, false)
  })
  default = null
}

locals {
  cdc = var.cdc_capture == null ? {} : { inventory = var.cdc_capture }
}

resource "azurerm_eventhub_namespace" "cdc" {
  for_each                      = local.cdc
  name                          = each.value.namespace
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  sku                           = "Standard"
  capacity                      = 1
  local_authentication_enabled  = false
  public_network_access_enabled = each.value.public_ingress
  tags                          = local.common_tags

  identity { type = "SystemAssigned" }
}

resource "azurerm_storage_container" "cdc" {
  for_each              = var.cdc_capture == null ? toset([]) : toset(["cdc-capture", "cdc-validated"])
  name                  = each.key
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "capture_writer" {
  for_each             = local.cdc
  scope                = azurerm_storage_container.cdc["cdc-capture"].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_eventhub_namespace.cdc[each.key].identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "cdc_job" {
  for_each             = azurerm_storage_container.cdc
  scope                = each.value.id
  role_definition_name = each.key == "cdc-capture" ? "Storage Blob Data Reader" : "Storage Blob Data Contributor"
  principal_id         = var.cdc_capture.job_principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "cdc_sender" {
  for_each             = local.cdc
  scope                = azapi_resource.inventory[each.key].id
  role_definition_name = "Azure Event Hubs Data Sender"
  principal_id         = each.value.producer_principal_id
  principal_type       = "ServicePrincipal"
}

# AzureRM 4.58 lacks Capture managed identity configuration.
resource "azapi_resource" "inventory" {
  for_each  = local.cdc
  type      = "Microsoft.EventHub/namespaces/eventhubs@2024-01-01"
  name      = "inventory"
  parent_id = azurerm_eventhub_namespace.cdc[each.key].id
  body = {
    properties = {
      partitionCount = 2
      retentionDescription = {
        cleanupPolicy        = "Delete"
        retentionTimeInHours = 24
      }
      captureDescription = {
        enabled           = true
        encoding          = "Avro"
        intervalInSeconds = 60
        sizeLimitInBytes  = 10485760
        skipEmptyArchives = true
        destination = {
          name     = "EventHubArchive.AzureBlockBlob"
          identity = { type = "SystemAssigned" }
          properties = {
            archiveNameFormat        = "{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}"
            blobContainer            = azurerm_storage_container.cdc["cdc-capture"].name
            storageAccountResourceId = azurerm_storage_account.main.id
          }
        }
      }
    }
  }

  depends_on = [azurerm_role_assignment.capture_writer]
}
