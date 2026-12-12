terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
  }
}
provider "azurerm" {
  features {}
}
provider "azapi" {}
variable "name" {
  type    = string
  default = "edgeaks"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,18}[a-z0-9]$", var.name))
    error_message = "Choose a DNS-safe cluster name of 4–20 characters."
  }
}
variable "location" { type = string }
variable "site" {
  type = object({ custom_location_id = string, logical_network_id = string, subnet = string })
  validation {
    condition     = can(regex("(?i)/providers/Microsoft.ExtendedLocation/customLocations/[^/]+$", var.site.custom_location_id)) && can(regex("(?i)/providers/Microsoft.AzureStackHCI/logicalNetworks/[^/]+$", var.site.logical_network_id)) && can(cidrnetmask(var.site.subnet)) && endswith(var.site.subnet, "/24") && !startswith(var.site.subnet, "10.244.") && !can(regex("^10\\.(9[6-9]|10[0-9]|11[01])\\.", var.site.subnet))
    error_message = "Provide the registered custom location, static Azure Local logical network and a /24 LAN disjoint from the pod and service CIDRs."
  }
}
variable "kubernetes_version" {
  type = string
  validation {
    condition     = can(regex("^v?[0-9]+\\.[0-9]+\\.[0-9]+$", var.kubernetes_version))
    error_message = "Choose a full Kubernetes version available in the deployed Azure Local custom location."
  }
}
variable "admin_group_object_id" { type = string }
variable "runtime_principal_id" {
  type        = string
  description = "Tenant service principal object ID of the Kubernetes Runtime resource provider for the Arc Networking extension."
}
variable "ssh_public_key" { type = string }
variable "control_planes" {
  type    = number
  default = 3
  validation {
    condition     = contains([3, 5], var.control_planes)
    error_message = "Use three or five control-plane nodes for quorum."
  }
}
variable "worker_count" {
  type    = number
  default = 3
  validation {
    condition     = var.worker_count >= 3 && floor(var.worker_count) == var.worker_count
    error_message = "Use at least three Linux workers for rolling maintenance."
  }
}
variable "git_source" {
  type = object({ url = string, commit = string, path = string })
  validation {
    condition     = startswith(var.git_source.url, "https://") && can(regex("^[0-9a-f]{40}$", var.git_source.commit)) && startswith(var.git_source.path, "./")
    error_message = "Provide an HTTPS source, exact 40-character commit and relative Kustomize directory."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags          = merge({ Environment = "dev", Workload = "azure-local-aks", ManagedBy = "Terraform", Owner = "platform-team", CostCenter = "unassigned", DataClassification = "Internal" }, var.tags)
  control_vip   = cidrhost(var.site.subnet, 8)
  service_range = "${cidrhost(var.site.subnet, 193)}-${cidrhost(var.site.subnet, 222)}"
}
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}-local"
  location = var.location
  tags     = local.tags
}
resource "azapi_resource" "cluster" {
  type      = "Microsoft.Kubernetes/connectedClusters@2024-01-01"
  name      = var.name
  parent_id = azurerm_resource_group.main.id
  location  = var.location
  identity { type = "SystemAssigned" }
  body = {
    kind       = "ProvisionedCluster"
    properties = { agentPublicKeyCertificate = "", aadProfile = { enableAzureRBAC = true } }
  }
  tags = local.tags
}
resource "azapi_resource" "provisioned" {
  type      = "Microsoft.HybridContainerService/provisionedClusterInstances@2024-01-01"
  name      = "default"
  parent_id = azapi_resource.cluster.id
  body = {
    extendedLocation = { type = "CustomLocation", name = var.site.custom_location_id }
    properties = {
      kubernetesVersion    = var.kubernetes_version
      linuxProfile         = { ssh = { publicKeys = [{ keyData = var.ssh_public_key }] } }
      controlPlane         = { count = var.control_planes, vmSize = "Standard_A4_v2", controlPlaneEndpoint = { hostIP = local.control_vip } }
      agentPoolProfiles    = [{ name = "workers", count = var.worker_count, osType = "Linux", vmSize = "Standard_A4_v2" }]
      cloudProviderProfile = { infraNetworkProfile = { vnetSubnetIds = [var.site.logical_network_id] } }
      networkProfile       = { networkPolicy = "calico", podCidr = "10.244.0.0/16", loadBalancerProfile = { count = 0 } }
      storageProfile       = { nfsCsiDriver = { enabled = false }, smbCsiDriver = { enabled = false } }
    }
  }
}
resource "azurerm_role_assignment" "operators" {
  for_each             = toset(["Azure Arc Kubernetes Cluster Admin", "Azure Arc Enabled Kubernetes Cluster User Role"])
  role_definition_name = each.value
  scope                = azapi_resource.cluster.id
  principal_id         = var.admin_group_object_id
  principal_type       = "Group"
}
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.name}-local"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "cluster" {
  name                           = "control-plane"
  target_resource_id             = azapi_resource.cluster.id
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.main.id
  log_analytics_destination_type = "Dedicated"
  enabled_log { category = "kube-apiserver" }
  enabled_log { category = "kube-audit-admin" }
  depends_on = [azapi_resource.provisioned]
}
locals {
  extensions = {
    arcnetworking           = { type = "microsoft.arcnetworking", settings = { k8sRuntimeFpaObjectId = var.runtime_principal_id } }
    azuremonitor-containers = { type = "Microsoft.AzureMonitor.Containers", settings = { logAnalyticsWorkspaceResourceID = azurerm_log_analytics_workspace.main.id } }
    azurepolicy             = { type = "Microsoft.PolicyInsights", settings = {} }
    flux                    = { type = "microsoft.flux", settings = {} }
  }
}
resource "azurerm_arc_kubernetes_cluster_extension" "addons" {
  for_each               = local.extensions
  name                   = each.key
  cluster_id             = azapi_resource.cluster.id
  extension_type         = each.value.type
  release_train          = "Stable"
  configuration_settings = each.value.settings
  identity { type = "SystemAssigned" }
  depends_on = [azapi_resource.provisioned]
}
resource "azapi_resource" "addresses" {
  type       = "Microsoft.KubernetesRuntime/loadBalancers@2024-03-01"
  parent_id  = azapi_resource.cluster.id
  name       = "applications"
  body       = { properties = { addresses = [local.service_range], advertiseMode = "ARP", serviceSelector = { "app.kubernetes.io/part-of" = "azure-local-baseline" } } }
  depends_on = [azurerm_arc_kubernetes_cluster_extension.addons["arcnetworking"]]
}
resource "azurerm_resource_policy_assignment" "unprivileged" {
  name                 = "baseline-no-privileged"
  resource_id          = azapi_resource.cluster.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/95edb821-ddaf-4404-9732-666045e056b4"
  parameters           = jsonencode({ effect = { value = "Deny" }, namespaces = { value = ["local-baseline"] } })
  depends_on           = [azurerm_arc_kubernetes_cluster_extension.addons["azurepolicy"]]
}
resource "azurerm_kubernetes_flux_configuration" "baseline" {
  name       = "local-baseline"
  cluster_id = azapi_resource.cluster.id
  namespace  = "flux-system"
  scope      = "cluster"
  git_repository {
    url                      = var.git_source.url
    reference_type           = "commit"
    reference_value          = var.git_source.commit
    sync_interval_in_seconds = 300
    timeout_in_seconds       = 120
  }
  kustomizations {
    name                       = "applications"
    path                       = var.git_source.path
    wait                       = true
    garbage_collection_enabled = true
    timeout_in_seconds         = 300
    sync_interval_in_seconds   = 300
    retry_interval_in_seconds  = 60
  }
  depends_on = [azurerm_arc_kubernetes_cluster_extension.addons["flux"], azapi_resource.addresses]
}
output "control_plane_vip" { value = local.control_vip }
output "load_balancer_range" { value = local.service_range }
output "cluster_id" { value = azapi_resource.cluster.id }
