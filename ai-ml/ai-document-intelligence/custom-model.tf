variable "custom_model" {
  description = "Set {} to stage custom training. Supply a promoted version to add the timer Function."
  type        = object({ model_id = optional(string, "") })
  default     = null
  validation {
    condition     = var.custom_model == null ? true : (var.custom_model.model_id == "" || can(regex("^[a-z][a-z0-9-]{0,40}-v[1-9][0-9]{0,5}$", var.custom_model.model_id)))
    error_message = "Use a versioned model ID such as warehouse-v1."
  }
}
locals {
  custom_enabled    = var.custom_model != null
  custom_worker     = try(var.custom_model.model_id != "", false)
  custom_containers = local.custom_enabled ? toset(["model-training", "model-releases"]) : toset([])
}
resource "azurerm_storage_container" "models" {
  for_each              = local.custom_containers
  name                  = each.value
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}
resource "azurerm_role_assignment" "training_reader" {
  count                = local.custom_enabled ? 1 : 0
  scope                = "${azurerm_storage_account.main.id}/blobServices/default/containers/${azurerm_storage_container.models["model-training"].name}"
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_cognitive_account.docintel.identity[0].principal_id
}

resource "azurerm_storage_account" "host" {
  count                           = local.custom_worker ? 1 : 0
  name                            = "stform${substr(sha256(azurerm_storage_account.main.name), 0, 17)}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = local.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.common_tags
}
resource "azurerm_service_plan" "forms" {
  count               = local.custom_worker ? 1 : 0
  name                = "asp-${local.docintel_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = local.common_tags
}
resource "azurerm_linux_function_app" "forms" {
  count                       = local.custom_worker ? 1 : 0
  name                        = "fn-${local.docintel_name}"
  resource_group_name         = azurerm_resource_group.main.name
  location                    = local.location
  service_plan_id             = azurerm_service_plan.forms[0].id
  storage_account_name        = azurerm_storage_account.host[0].name
  storage_account_access_key  = azurerm_storage_account.host[0].primary_access_key
  functions_extension_version = "~4"
  https_only                  = true
  tags                        = local.common_tags
  identity { type = "SystemAssigned" }
  site_config {
    always_on = true
    application_stack { python_version = "3.12" }
  }
  app_settings = {
    MODEL_ID                       = var.custom_model.model_id
    BLOB_ENDPOINT                  = azurerm_storage_account.main.primary_blob_endpoint
    DOCUMENT_ENDPOINT              = azurerm_cognitive_account.docintel.endpoint
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
    ENABLE_ORYX_BUILD              = "true"
  }
}
locals {
  worker_grants = local.custom_worker ? {
    input   = { container = azurerm_storage_container.documents.name, role = "Storage Blob Data Reader" }
    release = { container = azurerm_storage_container.models["model-releases"].name, role = "Storage Blob Data Reader" }
    result  = { container = azurerm_storage_container.results.name, role = "Storage Blob Data Contributor" }
  } : {}
}
resource "azurerm_role_assignment" "form_blobs" {
  for_each             = local.worker_grants
  scope                = "${azurerm_storage_account.main.id}/blobServices/default/containers/${each.value.container}"
  principal_id         = azurerm_linux_function_app.forms[0].identity[0].principal_id
  role_definition_name = each.value.role
}
resource "azurerm_role_assignment" "form_inference" {
  count                = local.custom_worker ? 1 : 0
  scope                = azurerm_cognitive_account.docintel.id
  role_definition_name = "Cognitive Services User"
  principal_id         = azurerm_linux_function_app.forms[0].identity[0].principal_id
}
output "model_settings" {
  value = local.custom_enabled ? {
    blob_endpoint     = azurerm_storage_account.main.primary_blob_endpoint
    document_endpoint = azurerm_cognitive_account.docintel.endpoint
  } : null
}
