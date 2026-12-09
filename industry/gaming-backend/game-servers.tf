resource "azurerm_kubernetes_cluster" "main" {
  name                = local.aks_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  dns_prefix          = local.aks_name
  kubernetes_version  = var.aks_kubernetes_version

  oidc_issuer_enabled = false

  node_provisioning_profile {
    mode = "Manual"
  }

  default_node_pool {
    name                         = "system"
    node_count                   = 2
    vm_size                      = var.aks_system_vm_size
    vnet_subnet_id               = azurerm_subnet.aks.id
    os_disk_size_gb              = 128
    type                         = "VirtualMachineScaleSets"
    only_critical_addons_enabled = true

    upgrade_settings {
      max_surge = "33%"
    }
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin    = "azure"
    network_policy    = "azure"
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
  }

  dynamic "oms_agent" {
    for_each = var.enable_monitoring ? [1] : []
    content {
      log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
    }
  }

  azure_policy_enabled = true

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Game server node pool — compute-optimised, autoscaler enabled
# ---------------------------------------------------------------------------

resource "azurerm_kubernetes_cluster_node_pool" "game_servers" {
  name                  = "gamesvr"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.aks_game_vm_size
  node_count            = var.aks_game_node_count
  vnet_subnet_id        = azurerm_subnet.aks.id
  os_disk_size_gb       = 128
  mode                  = "User"

  auto_scaling_enabled = true
  min_count            = var.aks_game_min_count
  max_count            = var.aks_game_max_count

  node_labels = {
    "workload-type" = "game-server"
  }

  node_taints = ["workload-type=game-server:NoSchedule"]

  upgrade_settings {
    max_surge = "33%"
  }

  tags = local.tags
}

# ---------------------------------------------------------------------------
# RBAC: AKS managed identity → ACR pull (optional, for private container images)
# ---------------------------------------------------------------------------

moved {
  from = azurerm_role_assignment.aks_law_monitoring
  to   = azurerm_role_assignment.aks_law_monitoring[0]
}

resource "azurerm_role_assignment" "aks_law_monitoring" {
  count = var.enable_monitoring ? 1 : 0

  scope                = azurerm_log_analytics_workspace.main[0].id
  role_definition_name = "Log Analytics Contributor"
  principal_id         = azurerm_kubernetes_cluster.main.oms_agent[0].oms_agent_identity[0].object_id
}
