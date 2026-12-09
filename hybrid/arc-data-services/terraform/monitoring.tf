resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = local.workspace_name
  resource_group_name = local.resource_group_name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.tags
}

# Keep the existing optional identity for consumers who assigned it other roles.
# Arc operates with the system-assigned identity of the preinstalled extension.
resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-arc-data-services"
  resource_group_name = local.resource_group_name
  location            = var.location
  tags                = local.tags
}
