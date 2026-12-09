# Resource Group
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

# Random string for unique resource names
resource "random_string" "unique" {
  length  = 6
  special = false
  upper   = false
}
