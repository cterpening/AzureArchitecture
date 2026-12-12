param routeServerName string
param name string
param nodes object
param asn int

resource server 'Microsoft.Network/virtualHubs@2023-11-01' existing = { name: routeServerName }
@batchSize(1)
resource connections 'Microsoft.Network/virtualHubs/bgpConnections@2023-11-01' = [for edge in items(nodes): {
  parent: server
  name: '${name}-${edge.key}'
  properties: { peerIp: edge.value.routerIp, peerAsn: asn }
}]
