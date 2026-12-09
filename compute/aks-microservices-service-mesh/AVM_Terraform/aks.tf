module "cluster_main" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name               = local.aks_cluster_name
  location           = azurerm_resource_group.main.location
  dns_prefix         = "${var.project_name}-${var.environment}"
  kubernetes_version = var.kubernetes_version
  tags               = local.common_tags
  parent_id          = azurerm_resource_group.main.id
  default_agent_pool = {
    name                = "system"
    min_count           = var.enable_auto_scaling ? var.node_min_count : null
    max_count           = var.enable_auto_scaling ? var.node_max_count : null
    enable_auto_scaling = var.enable_auto_scaling
    vm_size             = var.system_node_vm_sku
    os_disk_size_gb     = 128
    vnet_subnet_id      = azurerm_subnet.aks_nodes.id
    pod_subnet_id       = azurerm_subnet.aks_pods.id
    count_of            = var.enable_auto_scaling ? null : var.system_node_count
    availability_zones  = ["1", "2", "3"]
    node_taints         = ["CriticalAddonsOnly=true:NoSchedule"]
  }
  network_profile = {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "cilium"
    load_balancer_sku   = "standard"
    outbound_type       = "loadBalancer"
  }
  managed_identities = {
    system_assigned            = false
    user_assigned_resource_ids = [azurerm_user_assigned_identity.aks.id]
  }
  enable_rbac = true
  addon_profile_key_vault_secrets_provider = {
    enabled = true
    config = {
      enable_secret_rotation = true
      rotation_poll_interval = "2m"
    }
  }
  aad_profile = {
    managed           = true
    enable_azure_rbac = true
  }
  addon_profile_azure_policy = {
    enabled = true
  }
  auto_scaler_profile = {
    balance_similar_node_groups = true
    skip_nodes_with_system_pods = true
  }
  maintenanceconfiguration = {
    auto_upgrade = {
      name = "aksManagedAutoUpgradeSchedule"
      maintenance_window = {
        duration_hours = 4
        schedule = {
          weekly = {
            day_of_week    = "Sunday"
            interval_weeks = 1
          }
        }
        start_time = "00:00"
        utc_offset = "+00:00"
      }
    }
  }
  addon_profile_oms_agent = var.enable_monitoring ? { enabled = true, config = { log_analytics_workspace_resource_id = try(azurerm_log_analytics_workspace.main[0].id, null) } } : null
  service_mesh_profile    = var.service_mesh_mode == "Istio" ? { mode = "Istio", istio = { components = { ingress_gateways = [{ mode = "Internal", enabled = false }, { mode = "External", enabled = var.enable_ingress_gateway }] } } } : null
  enable_telemetry        = var.enable_avm_telemetry
}

resource "azurerm_kubernetes_cluster_node_pool" "user" {
  name                  = "user"
  kubernetes_cluster_id = module.cluster_main.resource_id
  vm_size               = var.user_node_vm_sku
  node_count            = var.enable_auto_scaling ? null : var.user_node_count
  min_count             = var.enable_auto_scaling ? var.node_min_count : null
  max_count             = var.enable_auto_scaling ? var.node_max_count : null
  enable_auto_scaling   = var.enable_auto_scaling
  vnet_subnet_id        = azurerm_subnet.aks_nodes.id
  pod_subnet_id         = azurerm_subnet.aks_pods.id
  os_disk_size_gb       = 128
  zones                 = ["1", "2", "3"]
  tags                  = local.common_tags

  node_taints = []
  node_labels = { "nodepool-type" = "user", "app" = "microservices" }
}
