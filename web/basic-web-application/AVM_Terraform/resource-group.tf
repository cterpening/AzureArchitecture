# Resource Group
# Uses existing resource group if resource_group_name is provided, otherwise creates a new one
resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name != null ? var.resource_group_name : "${var.resource_prefix}-rg"
  location = local.location
  tags     = var.tags
}
