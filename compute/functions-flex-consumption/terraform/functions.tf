
moved {
  from = azurerm_application_insights.main
  to   = azurerm_application_insights.main[0]
}

resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = local.appi_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = one(azurerm_log_analytics_workspace.main[*].id)
  application_type    = "web"
  tags                = local.tags
}

resource "azurerm_storage_account" "main" {
  name                            = local.storage_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

resource "azurerm_service_plan" "flex" {
  name                = local.plan_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "FC1"
  tags                = local.tags
}

resource "azurerm_storage_container" "releases" {
  name                  = "function-releases"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_function_app_flex_consumption" "main" {
  name                        = local.func_name
  location                    = azurerm_resource_group.main.location
  resource_group_name         = azurerm_resource_group.main.name
  service_plan_id             = azurerm_service_plan.flex.id
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.main.primary_blob_endpoint}${azurerm_storage_container.releases.name}"
  storage_authentication_type = "SystemAssignedIdentity"
  runtime_name                = var.content_foundry_account == null ? "dotnet-isolated" : "python"
  runtime_version             = var.content_foundry_account == null ? var.dotnet_version : "3.12"
  maximum_instance_count      = 100
  instance_memory_in_mb       = 2048
  https_only                  = true
  tags                        = local.tags

  identity {
    type = "SystemAssigned"
  }

  site_config {
    application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)
  }

  app_settings = merge({
    # AzureRM 4.58 uses the identity-based host connection when this key is empty.
    AzureWebJobsStorage              = ""
    AzureWebJobsStorage__accountName = azurerm_storage_account.main.name
    }, var.sci_storage_account_name == null ? {} : {
    SCI_STORAGE_BLOB_ENDPOINT = azurerm_storage_account.sci[0].primary_blob_endpoint
  }, local.content_settings)
}

resource "azurerm_role_assignment" "host_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.main.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
