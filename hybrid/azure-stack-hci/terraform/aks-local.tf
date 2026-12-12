variable "aks_local" {
  description = "Optional AKS workload cluster on a prepared Azure Local custom location and static logical network, with namespace-scoped Flux delivery."
  type = object({
    cluster_name       = string, custom_location_id = string, logical_network_id = string, control_plane_ip = string
    kubernetes_version = string, vm_size = string, admin_group_id = string, ssh_public_key = string
    repository         = string, branch = string, path = string, git_secret = optional(string)
  })
  default = null
  validation {
    condition = var.aks_local == null ? true : try(
      can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.ExtendedLocation/customLocations/[^/]+$", var.aks_local.custom_location_id)) &&
      can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.AzureStackHCI/logicalNetworks/[^/]+$", var.aks_local.logical_network_id)) &&
      cidrhost("${var.aks_local.control_plane_ip}/32", 0) == var.aks_local.control_plane_ip && length(regexall(":", var.aks_local.control_plane_ip)) == 0 &&
      can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.aks_local.kubernetes_version)) &&
      can(regex("^https://[^ @]+$", var.aks_local.repository)) && can(regex("^\\./[A-Za-z0-9_/-]+$", var.aks_local.path)) &&
      length(trimspace(var.aks_local.branch)) > 0,
      false
    )
    error_message = "Supply an Azure Local custom location, logical network, reserved control-plane IPv4, exact site-supported version, protected HTTPS repository, branch and relative path."
  }
}

resource "azurerm_arc_kubernetes_provisioned_cluster" "edge" {
  count               = var.aks_local == null ? 0 : 1
  name                = var.aks_local.cluster_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  tags                = local.common_tags
  identity { type = "SystemAssigned" }
  azure_active_directory {
    admin_group_object_ids = [var.aks_local.admin_group_id]
    azure_rbac_enabled     = false
  }
}

resource "azapi_resource" "edge_instance" {
  count     = var.aks_local == null ? 0 : 1
  type      = "Microsoft.HybridContainerService/provisionedClusterInstances@2024-01-01"
  name      = "default"
  parent_id = azurerm_arc_kubernetes_provisioned_cluster.edge[0].id
  body = {
    extendedLocation = { name = var.aks_local.custom_location_id, type = "CustomLocation" }
    properties = {
      kubernetesVersion = var.aks_local.kubernetes_version
      linuxProfile      = { ssh = { publicKeys = [{ keyData = var.aks_local.ssh_public_key }] } }
      controlPlane      = { count = 3, vmSize = var.aks_local.vm_size, controlPlaneEndpoint = { hostIP = var.aks_local.control_plane_ip } }
      agentPoolProfiles = [{
        name = "edge", count = 2, vmSize = var.aks_local.vm_size, osType = "Linux", nodeLabels = { workload = "edge" }
      }]
      networkProfile       = { networkPolicy = "calico", loadBalancerProfile = { count = 1 } }
      cloudProviderProfile = { infraNetworkProfile = { vnetSubnetIds = [var.aks_local.logical_network_id] } }
    }
  }
}

resource "azurerm_arc_kubernetes_cluster_extension" "delivery" {
  count          = var.aks_local == null ? 0 : 1
  name           = "flux"
  cluster_id     = azurerm_arc_kubernetes_provisioned_cluster.edge[0].id
  extension_type = "microsoft.flux"
  release_train  = "stable"
  identity { type = "SystemAssigned" }
  depends_on     = [azapi_resource.edge_instance]
}

resource "azurerm_arc_kubernetes_flux_configuration" "delivery" {
  count      = var.aks_local == null ? 0 : 1
  name       = "edge-receipts"
  cluster_id = azurerm_arc_kubernetes_provisioned_cluster.edge[0].id
  namespace  = "edge-receipts"
  scope      = "namespace"
  git_repository {
    url                      = var.aks_local.repository
    reference_type           = "branch"
    reference_value          = var.aks_local.branch
    local_auth_reference     = var.aks_local.git_secret
    sync_interval_in_seconds = 60
  }
  kustomizations {
    name                       = "receipts"
    path                       = var.aks_local.path
    garbage_collection_enabled = true
    recreating_enabled         = false
    timeout_in_seconds         = 300
  }
  depends_on = [azurerm_arc_kubernetes_cluster_extension.delivery]
}
