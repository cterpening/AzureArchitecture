# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "cluster_main" {
  source  = "Azure/avm-res-kusto-cluster/azurerm"
  version = "0.3.0"

  name                          = "adx${var.environment}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  tags                          = local.tags
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
  sku = {
    name     = "Dev(No SLA)_Standard_D11_v2"
    capacity = 1
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_kusto_database" "main" {
  name                = "telemetry-db"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  cluster_name        = module.cluster_main.resource.name

  hot_cache_period   = "P7D"
  soft_delete_period = "P30D"
}
