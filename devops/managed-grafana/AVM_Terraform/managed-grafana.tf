# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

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

module "grafana" {
  source  = "Azure/avm-res-dashboard-grafana/azurerm"
  version = "0.1.0"

  name                              = "amg-${var.project_name}-${local.resource_suffix}"
  location                          = azurerm_resource_group.main.location
  api_key_enabled                   = true
  deterministic_outbound_ip_enabled = true
  public_network_access_enabled     = true
  sku                               = "Standard"
  grafana_major_version             = "10"
  tags                              = local.common_tags
  parent_id                         = azurerm_resource_group.main.id
  managed_identities = {
    system_assigned = true
  }
  zone_redundancy_enabled = false
  enable_telemetry        = var.enable_avm_telemetry
}

resource "azurerm_role_assignment" "grafana_monitoring_reader" {
  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Monitoring Reader"
  principal_id         = module.grafana.system_assigned_mi_principal_id
}

resource "azurerm_role_assignment" "deployer_grafana_admin" {
  scope              = module.grafana.resource_id
  role_definition_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/22926164-76b3-42b3-bc55-97df8dab3e41"
  principal_id       = data.azurerm_client_config.current.object_id
}
