# Resource Group
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${local.environment}-${local.resource_suffix}"
  location = local.location
  tags     = local.common_tags
}