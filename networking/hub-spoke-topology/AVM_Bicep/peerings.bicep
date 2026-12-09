param hubName string
param spokeName string
param advertiseGateway bool
param useHubGateway bool

resource hub 'Microsoft.Network/virtualNetworks@2023-05-01' existing = {
  name: hubName
}

resource spoke 'Microsoft.Network/virtualNetworks@2023-05-01' existing = {
  name: spokeName
}

resource hubToSpoke 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = {
  parent: hub
  name: 'peer-${hubName}-to-${spokeName}'
  properties: {
    remoteVirtualNetwork: { id: spoke.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: advertiseGateway
    useRemoteGateways: false
  }
}

resource spokeToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = {
  parent: spoke
  name: 'peer-${spokeName}-to-${hubName}'
  properties: {
    remoteVirtualNetwork: { id: hub.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: useHubGateway
  }
  dependsOn: [hubToSpoke]
}
