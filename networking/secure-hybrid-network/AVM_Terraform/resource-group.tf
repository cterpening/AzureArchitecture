resource "azurerm_resource_group" "main" {
  name     = "rg-${local.resource_suffix}"
  location = local.location
  tags     = local.common_tags
}
