variable "switchless" {
  description = "Validated switchless network profile, OEM site deploymentData and deployment mode for the registered physical cluster."
  type = object({
    mode     = optional(string, "Validate")
    profile  = any
    siteData = any
  })
  default = null
  validation {
    condition = var.switchless == null ? true : try(
      contains(["Validate", "Deploy"], var.switchless.mode) &&
      contains([3, 4], length(var.switchless.profile.physicalNodes)) &&
      length(distinct(var.switchless.profile.arcNodeResourceIds)) == length(var.switchless.profile.physicalNodes) &&
      var.switchless.profile.hostNetwork.storageConnectivitySwitchless &&
      !var.switchless.profile.hostNetwork.enableStorageAutoIp &&
      length(var.switchless.profile.hostNetwork.storageNetworks) == 2 * (length(var.switchless.profile.physicalNodes) - 1) &&
      alltrue([for network in var.switchless.profile.hostNetwork.storageNetworks : length(network.storageAdapterIPInfo) == length(var.switchless.profile.physicalNodes)]) &&
    length(var.switchless.siteData.infrastructureNetwork) > 0, false)
    error_message = "Run the physical site checker for the three- or four-node dual-link profile and supply the site's existing infrastructure network."
  }
}
resource "azapi_resource" "switchless" {
  count     = var.switchless == null ? 0 : 1
  type      = "Microsoft.AzureStackHCI/clusters/deploymentSettings@2024-04-01"
  parent_id = azurerm_stack_hci_cluster.main.id
  name      = "default"
  body = {
    properties = {
      deploymentMode     = var.switchless.mode
      arcNodeResourceIds = var.switchless.profile.arcNodeResourceIds
      deploymentConfiguration = { scaleUnits = [{ deploymentData = merge(var.switchless.siteData, {
        physicalNodes = var.switchless.profile.physicalNodes, hostNetwork = var.switchless.profile.hostNetwork
      }) }] }
    }
  }
}
