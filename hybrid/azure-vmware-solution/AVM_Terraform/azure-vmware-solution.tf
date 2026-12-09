# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "avs_main" {
  source  = "Azure/avm-res-avs-privatecloud/azurerm"
  version = "0.13.1"

  name                       = "avs-${var.workload}-${var.environment}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tags                       = local.tags
  enable_telemetry           = var.enable_avm_telemetry
  resource_group_resource_id = azurerm_resource_group.main.id
  avs_network_cidr           = "192.168.48.0/22"
  management_cluster_size    = 3
  internet_enabled           = false
  sku_name                   = "av36"
}
