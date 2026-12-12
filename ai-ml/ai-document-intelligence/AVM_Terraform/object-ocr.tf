variable "object_ocr" {
  description = "Enable the object/text intersection Function and grant the Power Automate Document Intelligence connection's principal read-model access."
  type        = object({ document_reader_id = string })
  default     = null
}

resource "azurerm_storage_account" "object_host" {
  count                           = var.object_ocr == null ? 0 : 1
  name                            = "stobj${substr(sha256(azurerm_storage_account.main.name), 0, 18)}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = local.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.common_tags
}

resource "azurerm_service_plan" "objects" {
  count               = var.object_ocr == null ? 0 : 1
  name                = "asp-obj-${local.docintel_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = local.common_tags
}

resource "azurerm_linux_function_app" "objects" {
  count                       = var.object_ocr == null ? 0 : 1
  name                        = "fn-obj-${local.docintel_name}"
  resource_group_name         = azurerm_resource_group.main.name
  location                    = local.location
  service_plan_id             = azurerm_service_plan.objects[0].id
  storage_account_name        = azurerm_storage_account.object_host[0].name
  storage_account_access_key  = azurerm_storage_account.object_host[0].primary_access_key
  functions_extension_version = "~4"
  https_only                  = true
  tags                        = local.common_tags
  identity { type = "SystemAssigned" }
  site_config {
    always_on           = true
    minimum_tls_version = "1.2"
    application_stack { python_version = "3.12" }
  }
  app_settings = {
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
    ENABLE_ORYX_BUILD              = "true"
  }
}

resource "azurerm_role_assignment" "object_document_reader" {
  count                = var.object_ocr == null ? 0 : 1
  scope                = module.cognitive_docintel.resource_id
  role_definition_name = "Cognitive Services User"
  principal_id         = var.object_ocr.document_reader_id
}

output "object_match_url" {
  value = var.object_ocr == null ? null : "https://${azurerm_linux_function_app.objects[0].default_hostname}/api/match"
}
