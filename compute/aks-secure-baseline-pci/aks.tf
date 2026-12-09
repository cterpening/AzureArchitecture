resource "azurerm_kubernetes_cluster" "main" {
  name                    = local.aks_cluster_name
  location                = azurerm_resource_group.main.location
  resource_group_name     = azurerm_resource_group.main.name
  dns_prefix              = "${var.project_name}-${var.environment}"
  kubernetes_version      = var.kubernetes_version
  private_cluster_enabled = true
  tags                    = local.common_tags

  oidc_issuer_enabled = false

  node_provisioning_profile {
    mode               = "Manual"
    default_node_pools = "None"
  }

  default_node_pool {
    name                         = "system"
    node_count                   = var.enable_auto_scaling ? null : var.system_node_count
    min_count                    = var.enable_auto_scaling ? var.node_min_count : null
    max_count                    = var.enable_auto_scaling ? var.node_max_count : null
    auto_scaling_enabled         = var.enable_auto_scaling
    vm_size                      = var.node_vm_sku
    os_disk_size_gb              = 128
    vnet_subnet_id               = azurerm_subnet.aks_nodes.id
    pod_subnet_id                = azurerm_subnet.aks_pods.id
    only_critical_addons_enabled = true
    zones                        = ["1", "2", "3"]
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aks.id]
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "cilium"
    load_balancer_sku   = "standard"
    outbound_type       = "userDefinedRouting"
  }

  dynamic "oms_agent" {
    for_each = var.enable_monitoring ? [1] : []
    content {
      log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)
    }
  }
  azure_policy_enabled              = true
  role_based_access_control_enabled = true

  azure_active_directory_role_based_access_control {
    tenant_id          = data.azurerm_client_config.current.tenant_id
    azure_rbac_enabled = true
  }

  key_vault_secrets_provider {
    secret_rotation_enabled  = true
    secret_rotation_interval = "2m"
  }

  http_application_routing_enabled = false

  maintenance_window_auto_upgrade {
    frequency   = "Weekly"
    interval    = 1
    duration    = 4
    day_of_week = "Sunday"
    start_time  = "00:00"
    utc_offset  = "+00:00"
  }

  depends_on = [azurerm_firewall.main, azurerm_route_table.aks, azurerm_subnet_route_table_association.aks_nodes]
}

resource "azurerm_kubernetes_cluster_node_pool" "user" {
  name                  = "user"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.node_vm_sku
  node_count            = var.enable_auto_scaling ? null : var.system_node_count
  min_count             = var.enable_auto_scaling ? var.node_min_count : null
  max_count             = var.enable_auto_scaling ? var.node_max_count : null
  auto_scaling_enabled  = var.enable_auto_scaling
  vnet_subnet_id        = azurerm_subnet.aks_nodes.id
  pod_subnet_id         = azurerm_subnet.aks_pods.id
  os_disk_size_gb       = 128
  zones                 = ["1", "2", "3"]
  tags                  = local.common_tags
}
