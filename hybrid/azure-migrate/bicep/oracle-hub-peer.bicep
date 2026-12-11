param hubVnet string
param targetVnetId string
param targetName string

resource hub 'Microsoft.Network/virtualNetworks@2023-11-01' existing = {
  name: hubVnet
}

resource peering 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = {
  parent: hub
  name: 'to-${targetName}'
  properties: {
    remoteVirtualNetwork: { id: targetVnetId }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
  }
}
