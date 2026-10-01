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

resource "azurerm_kubernetes_fleet_manager" "main" {
  name                = local.fleet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  hub_profile {
    dns_prefix = "hub-${local.fleet_name}"
  }
}

resource "azurerm_kubernetes_fleet_member" "members" {
  for_each = { for idx, id in var.member_cluster_ids : tostring(idx) => id }

  name                  = "member-${each.key}"
  kubernetes_fleet_id   = azurerm_kubernetes_fleet_manager.main.id
  kubernetes_cluster_id = each.value
  group                 = "default"
}