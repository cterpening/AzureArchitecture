# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_subscription" "current" {}

resource "azurerm_resource_group" "monitoring" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}