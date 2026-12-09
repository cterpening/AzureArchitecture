# Azure Container Registry
resource "azurerm_container_registry" "acr" {
  name                = var.acr_name
  resource_group_name = azurerm_resource_group.aks.name
  location            = azurerm_resource_group.aks.location
  sku                 = var.acr_sku
  admin_enabled       = false
  tags                = var.tags

  dynamic "georeplications" {
    for_each = var.enable_acr_geo_replication && var.acr_sku == "Premium" ? var.acr_geo_replication_locations : []
    content {
      location                        = georeplications.value
      global_endpoint_routing_enabled = false
      tags                            = var.tags
    }
  }
}