resource "azurerm_resource_group" "main" {
  # CAF naming: rg-<workload>-<env>-<region-short>-<suffix>
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}
