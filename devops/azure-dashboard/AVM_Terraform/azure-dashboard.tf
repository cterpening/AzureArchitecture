# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "dashboard_main" {
  source  = "Azure/avm-res-portal-dashboard/azurerm"
  version = "0.3.0"

  name               = "dash-ops-${var.environment}"
  location           = azurerm_resource_group.main.location
  tags               = local.tags
  enable_telemetry   = var.enable_avm_telemetry
  parent_id          = azurerm_resource_group.main.id
  template_file_path = "${path.module}/dashboard.json"
}
