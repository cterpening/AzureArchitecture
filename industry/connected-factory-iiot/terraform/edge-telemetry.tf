variable "edge_telemetry" {
  description = "Edge publisher and cloud archiver Entra service principal object IDs."
  type = object({
    publisher_id = string
    archiver_id  = string
    cloud_archiver = optional(object({
      environment_id = string
      identity_id    = string
      client_id      = string
      image          = string
      registry       = string
    }))
  })
  default = null
}

resource "azurerm_storage_container" "measurements" {
  count                 = var.edge_telemetry == null ? 0 : 1
  name                  = "edge-measurements"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "edge_sender" {
  count                = var.edge_telemetry == null ? 0 : 1
  scope                = azurerm_eventhub.iot_events.id
  role_definition_name = "Azure Event Hubs Data Sender"
  principal_id         = var.edge_telemetry.publisher_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "edge_receiver" {
  count                = var.edge_telemetry == null ? 0 : 1
  scope                = azurerm_eventhub.iot_events.id
  role_definition_name = "Azure Event Hubs Data Receiver"
  principal_id         = var.edge_telemetry.archiver_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "measurement_writer" {
  count                = var.edge_telemetry == null ? 0 : 1
  scope                = azurerm_storage_container.measurements[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.edge_telemetry.archiver_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_container_app" "archiver" {
  count                        = try(var.edge_telemetry.cloud_archiver, null) == null ? 0 : 1
  name                         = "archive-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  container_app_environment_id = var.edge_telemetry.cloud_archiver.environment_id
  revision_mode                = "Single"
  tags                         = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [var.edge_telemetry.cloud_archiver.identity_id]
  }
  registry {
    server   = var.edge_telemetry.cloud_archiver.registry
    identity = var.edge_telemetry.cloud_archiver.identity_id
  }
  template {
    min_replicas = 1
    max_replicas = 1
    container {
      name   = "archiver"
      image  = var.edge_telemetry.cloud_archiver.image
      cpu    = 0.25
      memory = "0.5Gi"
      env {
        name  = "EVENT_HUB_NAMESPACE"
        value = "${azurerm_eventhub_namespace.main.name}.servicebus.windows.net"
      }
      env {
        name  = "ARCHIVE_BLOB_URL"
        value = azurerm_storage_account.main.primary_blob_endpoint
      }
      env {
        name  = "AZURE_CLIENT_ID"
        value = var.edge_telemetry.cloud_archiver.client_id
      }
    }
  }
  depends_on = [azurerm_role_assignment.edge_receiver, azurerm_role_assignment.measurement_writer]
}
