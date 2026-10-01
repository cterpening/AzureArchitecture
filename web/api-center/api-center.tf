# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_api_management" "main" {
  name                = "apim-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  publisher_name      = var.apim_publisher_name
  publisher_email     = var.apim_publisher_email
  sku_name            = var.apim_sku
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_resource_group_template_deployment" "api_center" {
  name                = "apic-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.common_tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.ApiCenter/services"
        apiVersion = "2024-03-01"
        name       = "apic-${var.project_name}-${local.resource_suffix}"
        location   = local.location
        tags       = local.common_tags
        identity   = { type = "SystemAssigned" }
        properties = {}
      }
    ]
    outputs = {
      apiCenterName = {
        type  = "string"
        value = "apic-${var.project_name}-${local.resource_suffix}"
      }
    }
  })
}