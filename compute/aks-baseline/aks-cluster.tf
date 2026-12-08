# AKS Cluster and Node Pools
# AKS Cluster
resource "azurerm_kubernetes_cluster" "aks" {
  name                            = var.cluster_name
  location                        = azurerm_resource_group.aks.location
  resource_group_name             = azurerm_resource_group.aks.name
  dns_prefix                      = var.dns_prefix
  kubernetes_version              = var.kubernetes_version
  sku_tier                        = var.sku_tier
  private_cluster_enabled         = var.enable_private_cluster
  api_server_authorized_ip_ranges = var.enable_private_cluster ? [] : var.authorized_ip_ranges

  # System Node Pool
  default_node_pool {
    name                = local.node_pools.system.name
    node_count          = var.system_node_count
    vm_size             = var.system_node_vm_size
    os_disk_size_gb     = var.system_node_os_disk_size_gb
    vnet_subnet_id      = azurerm_subnet.system_nodes.id
    pod_subnet_id       = azurerm_subnet.pods.id
    type                = "VirtualMachineScaleSets"
    enable_auto_scaling = false
    zones               = ["1", "2", "3"]

    node_labels = local.node_pools.system.labels
    node_taints = local.node_pools.system.taints

    upgrade_settings {
      max_surge = "33%"
    }

    tags = var.tags
  }

  # Identity
  identity {
    type = "SystemAssigned"
  }

  # Network Profile
  network_profile {
    network_plugin    = var.network_plugin
    network_policy    = var.network_policy
    service_cidr      = var.service_cidr
    dns_service_ip    = var.dns_service_ip
    load_balancer_sku = var.load_balancer_sku
    outbound_type     = var.outbound_type
  }

  # Azure AD Integration
  azure_active_directory_role_based_access_control {
    managed                = true
    azure_rbac_enabled     = var.enable_azure_rbac
    admin_group_object_ids = var.admin_group_object_ids
  }

  # OMS Agent (Container Insights)
  dynamic "oms_agent" {
    for_each = var.enable_monitoring && var.enable_oms_agent ? [1] : []
    content {
      log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
    }
  }

  # Azure Policy Add-on
  azure_policy_enabled = var.enable_azure_policy

  # Key Vault Secrets Provider
  dynamic "key_vault_secrets_provider" {
    for_each = var.enable_key_vault_secrets_provider ? [1] : []
    content {
      secret_rotation_enabled = true
    }
  }

  # Maintenance Window
  maintenance_window {
    allowed {
      day   = "Sunday"
      hours = [0, 1, 2, 3, 4, 5]
    }
  }

  # Auto Upgrade
  automatic_channel_upgrade = "stable"

  # Node OS Upgrade
  node_os_channel_upgrade = "NodeImage"

  tags = var.tags

  depends_on = [
    azurerm_subnet.system_nodes,
    azurerm_subnet.user_nodes,
    azurerm_subnet.pods
  ]
}

# User Node Pool
resource "azurerm_kubernetes_cluster_node_pool" "user" {
  name                  = local.node_pools.user.name
  kubernetes_cluster_id = azurerm_kubernetes_cluster.aks.id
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