@export()
type SwitchlessSettings = {
  mode: ('Validate' | 'Deploy')?
  profile: { arcNodeResourceIds: string[], physicalNodes: object[], hostNetwork: object }
  siteData: object
}
param clusterName string
param settings SwitchlessSettings
var profile = settings.profile
var nodes = length(profile.physicalNodes)
var valid = (nodes == 3 || nodes == 4) && length(union(profile.arcNodeResourceIds, [])) == nodes && profile.hostNetwork.storageConnectivitySwitchless && !profile.hostNetwork.enableStorageAutoIp && length(profile.hostNetwork.storageNetworks) == 2 * (nodes - 1) && reduce(profile.hostNetwork.storageNetworks, true, (ok, network) => ok && length(network.storageAdapterIPInfo) == nodes) && length(settings.siteData.infrastructureNetwork) > 0
resource cluster 'Microsoft.AzureStackHCI/clusters@2024-04-01' existing = { name: clusterName }
resource deployment 'Microsoft.AzureStackHCI/clusters/deploymentSettings@2024-04-01' = {
  parent: cluster
  name: 'default'
  properties: {
    deploymentMode: valid ? (settings.?mode ?? 'Validate') : fail('Run the physical site checker and supply the site infrastructure network.')
    arcNodeResourceIds: profile.arcNodeResourceIds
    deploymentConfiguration: {
      scaleUnits: [{
        deploymentData: union(settings.siteData, { physicalNodes: profile.physicalNodes, hostNetwork: profile.hostNetwork })
      }]
    }
  }
}
