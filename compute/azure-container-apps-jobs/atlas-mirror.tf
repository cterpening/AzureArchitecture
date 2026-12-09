variable "atlas_mirror" {
  description = "Optional single-collection Fabric publisher. Supply a digest-pinned ACR image and an existing identity with registry, vault and Fabric access."
  type = object({
    image              = string
    identity_id        = string
    identity_client_id = string
    atlas_secret_uri   = string
    source_database    = string
    source_collection  = string
    workspace_id       = string
    mirror_id          = string
    table_name         = string
    cron               = optional(string, "*/5 * * * *")
  })
  default = null

  validation {
    condition = var.atlas_mirror == null ? true : (
      can(regex("^[a-z0-9]+[.]azurecr[.]io/[^ @]+@sha256:[0-9a-f]{64}$", var.atlas_mirror.image)) &&
      can(regex("^https://[a-zA-Z0-9-]+[.]vault[.]azure[.]net/secrets/[a-zA-Z0-9-]+(/[0-9a-fA-F]+)?$", var.atlas_mirror.atlas_secret_uri)) &&
      can(regex("^[A-Za-z][A-Za-z0-9_]{0,79}$", var.atlas_mirror.table_name))
    )
    error_message = "Supply a digest-pinned Azure Container Registry image, a Key Vault secret URI and a simple Fabric table name."
  }
}

resource "azurerm_container_app_job" "atlas_mirror" {
  count                        = var.atlas_mirror == null ? 0 : 1
  name                         = "job-atlas-mirror-${var.environment}"
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  container_app_environment_id = azurerm_container_app_environment.main.id
  replica_timeout_in_seconds   = 600
  replica_retry_limit          = 1
  tags                         = local.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [var.atlas_mirror.identity_id]
  }
  registry {
    server   = split("/", var.atlas_mirror.image)[0]
    identity = var.atlas_mirror.identity_id
  }
  secret {
    name                = "atlas-uri"
    key_vault_secret_id = var.atlas_mirror.atlas_secret_uri
    identity            = var.atlas_mirror.identity_id
  }
  schedule_trigger_config {
    cron_expression          = var.atlas_mirror.cron
    parallelism              = 1
    replica_completion_count = 1
  }
  template {
    container {
      name   = "mirror"
      image  = var.atlas_mirror.image
      cpu    = 0.5
      memory = "1Gi"
      env {
        name        = "ATLAS_URI"
        secret_name = "atlas-uri"
      }
      dynamic "env" {
        for_each = {
          AZURE_CLIENT_ID     = var.atlas_mirror.identity_client_id
          ATLAS_DATABASE      = var.atlas_mirror.source_database
          ATLAS_COLLECTION    = var.atlas_mirror.source_collection
          FABRIC_WORKSPACE_ID = var.atlas_mirror.workspace_id
          FABRIC_MIRROR_ID    = var.atlas_mirror.mirror_id
          FABRIC_TABLE        = var.atlas_mirror.table_name
        }
        content {
          name  = env.key
          value = env.value
        }
      }
    }
  }
}
