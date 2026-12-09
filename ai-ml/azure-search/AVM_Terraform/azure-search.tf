# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "search_main" {
  source  = "Azure/avm-res-search-searchservice/azurerm"
  version = "0.4.0"

  name                = "srch-${var.environment}-${substr(md5("aisearch"), 0, 6)}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "standard"
  replica_count       = 1
  partition_count     = 1
  tags                = local.tags
  managed_identities  = { system_assigned = true }
  enable_telemetry    = var.enable_avm_telemetry
}
