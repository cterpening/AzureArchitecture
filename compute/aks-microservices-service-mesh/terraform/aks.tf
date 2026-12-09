resource "azurerm_kubernetes_cluster" "main" {
  name                = local.aks_cluster_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = "${var.project_name}-${var.environment}"
  kubernetes_version  = var.kubernetes_version
  tags                = local.common_tags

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
    vm_size                      = var.system_node_vm_sku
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
    outbound_type       = "loadBalancer"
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

  dynamic "service_mesh_profile" {
    for_each = var.service_mesh_mode == "Istio" ? [1] : []
    content {
      revisions                        = var.istio_revisions
      mode                             = "Istio"
      internal_ingress_gateway_enabled = false
      external_ingress_gateway_enabled = var.enable_ingress_gateway
    }
  }

  maintenance_window_auto_upgrade {
    frequency   = "Weekly"
    interval    = 1
    duration    = 4
    day_of_week = "Sunday"
    start_time  = "00:00"
    utc_offset  = "+00:00"
  }

  auto_scaler_profile {
    balance_similar_node_groups = true
    skip_nodes_with_system_pods = true
  }

  lifecycle {
    precondition {
      condition     = var.service_mesh_mode != "Istio" || length(var.istio_revisions) > 0
      error_message = "Set istio_revisions to a supported AKS mesh revision in the target region."
    }
  }
}

resource "azurerm_kubernetes_cluster_node_pool" "user" {
  name                  = "user"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.user_node_vm_sku
  node_count            = var.enable_auto_scaling ? null : var.user_node_count
  min_count             = var.enable_auto_scaling ? var.node_min_count : null
  max_count             = var.enable_auto_scaling ? var.node_max_count : null
  auto_scaling_enabled  = var.enable_auto_scaling
  vnet_subnet_id        = azurerm_subnet.aks_nodes.id
  pod_subnet_id         = azurerm_subnet.aks_pods.id
  os_disk_size_gb       = 128
  zones                 = ["1", "2", "3"]
  tags                  = local.common_tags

  node_taints = []
  node_labels = { "nodepool-type" = "user", "app" = "microservices" }
}
