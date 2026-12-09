# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_security_center_subscription_pricing" "containers" {
  tier          = "Standard"
  resource_type = "Containers"
}

module "cluster_main" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = "aks-${var.workload}-${var.environment}"
  location   = azurerm_resource_group.main.location
  dns_prefix = "aks-${var.workload}"
  tags       = local.tags
  security_profile = {
    defender = {
      security_monitoring = {
        enabled = true
      }
      log_analytics_workspace_resource_id = azurerm_log_analytics_workspace.main.id
    }
  }
  parent_id = azurerm_resource_group.main.id
  default_agent_pool = {
    name     = "system"
    vm_size  = "Standard_D2s_v3"
    count_of = 2
  }
  network_profile = {
    network_plugin    = "kubenet"
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_rbac      = true
  enable_telemetry = var.enable_avm_telemetry
}
