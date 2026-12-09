variable "conversation" {
  description = "Optional post-call analytics and knowledge mining. Omit the digest while preparing the dedicated index and image."
  type = object({
    image_digest          = optional(string, "")
    embedding_capacity    = optional(number, 10)
    completion_deployment = optional(string, "chat-model")
  })
  default = null
  validation {
    condition = var.conversation == null ? true : (
      (var.conversation.image_digest == "" || can(regex("^sha256:[a-f0-9]{64}$", var.conversation.image_digest))) &&
      can(regex("^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$", var.conversation.completion_deployment)) &&
      var.conversation.embedding_capacity >= 1 && floor(var.conversation.embedding_capacity) == var.conversation.embedding_capacity
    )
    error_message = "Use a sha256 image digest, an existing same-account completion deployment name and a positive integer embedding capacity."
  }
}

locals {
  calls_enabled   = var.conversation != null
  run_calls       = try(var.conversation.image_digest != "", false)
  call_containers = local.calls_enabled ? toset(["recordings", "insights"]) : toset([])
}

resource "azurerm_storage_account" "calls" {
  count                           = local.calls_enabled ? 1 : 0
  name                            = "${var.prefix}calls"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags
}

resource "azurerm_storage_container" "calls" {
  for_each              = local.call_containers
  name                  = each.value
  storage_account_id    = azurerm_storage_account.calls[0].id
  container_access_type = "private"
}

resource "azurerm_cognitive_deployment" "call_embeddings" {
  count                  = local.calls_enabled ? 1 : 0
  name                   = "call-embeddings"
  cognitive_account_id   = azurerm_cognitive_account.foundry.id
  version_upgrade_option = "NoAutoUpgrade"
  model {
    format  = "OpenAI"
    name    = "text-embedding-3-large"
    version = "1"
  }
  sku {
    name     = "Standard"
    capacity = var.conversation.embedding_capacity
  }
  depends_on = [azurerm_cognitive_deployment.model]
}

resource "azurerm_user_assigned_identity" "calls" {
  count               = local.calls_enabled ? 1 : 0
  name                = "${var.prefix}-calls"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}

locals {
  # Create grants at the artifact scopes used by the scheduled worker.
  call_roles = local.calls_enabled ? {
    recordings = { scope = azurerm_storage_container.calls["recordings"].id, role = "Storage Blob Data Reader" }
    insights   = { scope = azurerm_storage_container.calls["insights"].id, role = "Storage Blob Data Contributor" }
    classifier = { scope = azurerm_cognitive_account.foundry.id, role = "Cognitive Services User" }
    embedding  = { scope = azurerm_cognitive_account.foundry.id, role = "Cognitive Services OpenAI User" }
    index      = { scope = azurerm_search_service.knowledge.id, role = "Search Index Data Contributor" }
    image      = { scope = azurerm_container_registry.images.id, role = "AcrPull" }
  } : {}
}

resource "azurerm_role_assignment" "calls" {
  for_each             = local.call_roles
  scope                = each.value.scope
  role_definition_name = each.value.role
  principal_id         = azurerm_user_assigned_identity.calls[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_container_app_environment" "calls" {
  count               = local.run_calls ? 1 : 0
  name                = "${var.prefix}-call-env"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}

resource "azurerm_container_app_job" "calls" {
  count                        = local.run_calls ? 1 : 0
  name                         = "${var.prefix}-calls"
  location                     = var.location
  resource_group_name          = azurerm_resource_group.main.name
  container_app_environment_id = azurerm_container_app_environment.calls[0].id
  replica_timeout_in_seconds   = 3600
  replica_retry_limit          = 1
  tags                         = local.tags
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.calls[0].id]
  }
  registry {
    server   = azurerm_container_registry.images.login_server
    identity = azurerm_user_assigned_identity.calls[0].id
  }
  schedule_trigger_config {
    cron_expression          = "0 2 * * *"
    parallelism              = 1
    replica_completion_count = 1
  }
  template {
    container {
      name   = "calls"
      image  = "${azurerm_container_registry.images.login_server}/conversation-worker@${var.conversation.image_digest}"
      cpu    = 0.5
      memory = "1Gi"
      dynamic "env" {
        for_each = {
          CALL_COMPLETION_DEPLOYMENT = var.conversation.completion_deployment
          AZURE_CLIENT_ID            = azurerm_user_assigned_identity.calls[0].client_id
          STORAGE_ENDPOINT           = azurerm_storage_account.calls[0].primary_blob_endpoint
          CONTENT_ENDPOINT           = "https://${azurerm_cognitive_account.foundry.name}.services.ai.azure.com"
          OPENAI_ENDPOINT            = "https://${azurerm_cognitive_account.foundry.name}.openai.azure.com/openai/v1/"
          SEARCH_ENDPOINT            = "https://${azurerm_search_service.knowledge.name}.search.windows.net"
        }
        content {
          name  = env.key
          value = env.value
        }
      }
    }
  }
  depends_on = [azurerm_role_assignment.calls, azurerm_cognitive_deployment.call_embeddings]
}
