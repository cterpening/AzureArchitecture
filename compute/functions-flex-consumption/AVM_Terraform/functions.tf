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

module "plan_flex" {
  source  = "Azure/avm-res-web-serverfarm/azurerm"
  version = "2.1.0"

  name                   = local.plan_name
  location               = azurerm_resource_group.main.location
  os_type                = "Linux"
  sku_name               = "FC1"
  tags                   = local.tags
  parent_id              = azurerm_resource_group.main.id
  worker_count           = 1
  zone_balancing_enabled = false
  enable_telemetry       = var.enable_avm_telemetry
}

resource "azurerm_storage_container" "releases" {
  name                  = "function-releases"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

module "function_main" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                        = local.func_name
  location                    = azurerm_resource_group.main.location
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.main.primary_blob_endpoint}${azurerm_storage_container.releases.name}"
  storage_authentication_type = "SystemAssignedIdentity"
  maximum_instance_count      = 100
  instance_memory_in_mb       = 2048
  https_only                  = true
  tags                        = local.tags
  app_settings = merge({
    # AzureRM 4.58 uses the identity-based host connection when this key is empty.
    AzureWebJobsStorage              = ""
    AzureWebJobsStorage__accountName = azurerm_storage_account.main.name
    }, var.sci_storage_account_name == null ? {} : {
    SCI_STORAGE_BLOB_ENDPOINT = azurerm_storage_account.sci[0].primary_blob_endpoint
  }, local.content_settings)
  application_insights_connection_string = one(azurerm_application_insights.main[*].connection_string)
  site_config = {

  }
  managed_identities = {
    system_assigned = true
  }
  kind                                     = "functionapp"
  os_type                                  = "Linux"
  public_network_access_enabled            = true
  ftp_publish_basic_authentication_enabled = true
  parent_id                                = azurerm_resource_group.main.id
  service_plan_resource_id                 = module.plan_flex.resource_id
  function_app_uses_fc1                    = true
  fc1_runtime_name                         = var.content_foundry_account == null ? "dotnet-isolated" : "python"
  fc1_runtime_version                      = var.content_foundry_account == null ? var.dotnet_version : "3.12"
  enable_telemetry                         = var.enable_avm_telemetry
}

resource "azurerm_role_assignment" "host_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = module.function_main.system_assigned_mi_principal_id
  principal_type       = "ServicePrincipal"
}
