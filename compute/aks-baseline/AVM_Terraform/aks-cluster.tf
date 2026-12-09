# AKS Cluster and Node Pools
# AKS Cluster
module "cluster_aks" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name               = var.cluster_name
  location           = azurerm_resource_group.aks.location
  dns_prefix         = var.dns_prefix
  kubernetes_version = var.kubernetes_version
  tags               = var.tags
  depends_on         = [azurerm_subnet.system_nodes, azurerm_subnet.user_nodes, azurerm_subnet.pods]
  parent_id          = azurerm_resource_group.aks.id
  default_agent_pool = {
    name                = local.node_pools.system.name
    vm_size             = var.system_node_vm_size
    os_disk_size_gb     = var.system_node_os_disk_size_gb
    vnet_subnet_id      = azurerm_subnet.system_nodes.id
    pod_subnet_id       = azurerm_subnet.pods.id
    type                = "VirtualMachineScaleSets"
    enable_auto_scaling = false
    node_labels         = local.node_pools.system.labels
    node_taints         = local.node_pools.system.taints
    tags                = var.tags
    count_of            = var.system_node_count
    availability_zones  = ["1", "2", "3"]
    upgrade_settings = {
      max_surge = "33%"
    }
  }
  network_profile = {
    network_plugin    = var.network_plugin
    network_policy    = var.network_policy
    service_cidr      = var.service_cidr
    dns_service_ip    = var.dns_service_ip
    load_balancer_sku = var.load_balancer_sku
    outbound_type     = var.outbound_type
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_rbac = true
  aad_profile = {
    managed                = true
    admin_group_object_ids = var.admin_group_object_ids
    enable_azure_rbac      = var.enable_azure_rbac
  }
  api_server_access_profile = {
    enable_private_cluster = var.enable_private_cluster
    authorized_ip_ranges   = var.enable_private_cluster ? [] : var.authorized_ip_ranges
  }
  sku = {
    name = "Base"
    tier = var.sku_tier
  }
  addon_profile_azure_policy = {
    enabled = var.enable_azure_policy
  }
  maintenanceconfiguration = {
    default = {
      name = "default"
      time_in_week = [{
        day        = "Sunday"
        hour_slots = [0, 1, 2, 3, 4, 5]
      }]
    }
  }
  auto_upgrade_profile = {
    upgrade_channel         = "stable"
    node_os_upgrade_channel = "NodeImage"
  }
  addon_profile_oms_agent                  = var.enable_monitoring && var.enable_oms_agent ? { enabled = true, config = { log_analytics_workspace_resource_id = azurerm_log_analytics_workspace.main[0].id } } : null
  addon_profile_key_vault_secrets_provider = var.enable_key_vault_secrets_provider ? { enabled = true, config = { enable_secret_rotation = true, rotation_poll_interval = "2m" } } : null
  enable_telemetry                         = var.enable_avm_telemetry
}

# User Node Pool
resource "azurerm_kubernetes_cluster_node_pool" "user" {
  name                  = local.node_pools.user.name
  kubernetes_cluster_id = module.cluster_aks.resource_id
  vm_size               = var.user_node_vm_size
  os_disk_size_gb       = var.user_node_os_disk_size_gb
  vnet_subnet_id        = azurerm_subnet.user_nodes.id
  pod_subnet_id         = azurerm_subnet.pods.id
  enable_auto_scaling   = var.enable_auto_scaling
  min_count             = var.enable_auto_scaling ? var.user_node_count_min : null
  max_count             = var.enable_auto_scaling ? var.user_node_count_max : null
  node_count            = var.enable_auto_scaling ? null : var.user_node_count_min
  zones                 = ["1", "2", "3"]

  node_labels = local.node_pools.user.labels

  upgrade_settings {
    max_surge = "33%"
  }

  tags = var.tags
}
