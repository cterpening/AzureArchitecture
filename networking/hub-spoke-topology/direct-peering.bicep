param sourceVnetName string
param targetVnetName string
param sourceSpokeName string
param targetSpokeName string

resource source 'Microsoft.Network/virtualNetworks@2023-05-01' existing = { name: sourceVnetName }
resource target 'Microsoft.Network/virtualNetworks@2023-05-01' existing = { name: targetVnetName }

resource outbound 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = {
  parent: source
  name: 'direct-to-${targetSpokeName}'
  properties: {
    remoteVirtualNetwork: { id: target.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: false
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

resource inbound 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = {
  parent: target
  name: 'direct-to-${sourceSpokeName}'
  properties: {
    remoteVirtualNetwork: { id: source.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: false
    allowGatewayTransit: false
    useRemoteGateways: false
  }
  dependsOn: [outbound]
}
