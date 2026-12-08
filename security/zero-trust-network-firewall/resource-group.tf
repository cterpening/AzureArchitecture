resource "azurerm_resource_group" "main" {
  # CAF naming: rg-<workload>-<env>-<suffix>
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}
