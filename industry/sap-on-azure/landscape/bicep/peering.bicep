param vnetName string
param peeringName string
param remoteId string
param mode 'hub' | 'spoke' | 'recovery'

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' existing = { name: vnetName }
resource link 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: vnet
  name: peeringName
  properties: {
    remoteVirtualNetwork: { id: remoteId }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: mode != 'recovery'
    allowGatewayTransit: mode == 'hub'
    useRemoteGateways: mode == 'spoke'
  }
}
