param hubName string
param spokeId string
param peeringName string

resource hub 'Microsoft.Network/virtualNetworks@2024-05-01' existing = { name: hubName }
resource connection 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: hub
  name: peeringName
  properties: { remoteVirtualNetwork: { id: spokeId }, allowVirtualNetworkAccess: true, allowForwardedTraffic: true }
}
