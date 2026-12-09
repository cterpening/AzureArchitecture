# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_spring_cloud_service" "spring" {
  name                = "asa-${local.prefix}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = local.location
  sku_name            = "S0"

  log_stream_public_endpoint_enabled = false

  tags = local.tags
}

resource "azurerm_spring_cloud_app" "api" {
  name                = "api-service"
  resource_group_name = azurerm_resource_group.rg.name
  service_name        = azurerm_spring_cloud_service.spring.name

  identity {
    type = "SystemAssigned"
  }

  is_public = true
}

resource "azurerm_spring_cloud_java_deployment" "api_deployment" {
  name                = "default"
  spring_cloud_app_id = azurerm_spring_cloud_app.api.id
  instance_count      = 2
  jvm_options         = "-Xmx512m"
  runtime_version     = "Java_17"

  quota {
    cpu    = "500m"
    memory = "1Gi"
  }
}

resource "azurerm_spring_cloud_active_deployment" "api_active" {
  spring_cloud_app_id = azurerm_spring_cloud_app.api.id
  deployment_name     = azurerm_spring_cloud_java_deployment.api_deployment.name
}

resource "azurerm_key_vault" "kv" {
  name                       = "kv-${local.prefix}"
  location                   = local.location
  resource_group_name        = azurerm_resource_group.rg.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
  rbac_authorization_enabled = true
  tags                       = local.tags
}

resource "azurerm_role_assignment" "spring_kv_secrets" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_spring_cloud_app.api.identity[0].principal_id
}