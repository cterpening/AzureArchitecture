@description('Name of the existing hub in the platform resource group.')
param hubName string
@description('Full resource ID of the workload spoke, in the workload subscription.')
param workloadVnetId string

resource hub 'Microsoft.Network/virtualNetworks@2023-11-01' existing = { name: hubName }
resource workload 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = {
  parent: hub
  name: 'to-${last(split(workloadVnetId, '/'))}'
  properties: {
    remoteVirtualNetwork: { id: workloadVnetId }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}
