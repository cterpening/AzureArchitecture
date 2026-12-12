type edgeProfile = { zone: string, routerIp: string, standby: bool, underlayIpId: string?, tunnels: object[] }
type regionalProfile = {
  name: string
  region: string
  routeServerId: string
  subnetId: string
  workspaceId: string
  vaultId: string
  galleryImageId: string
  sshPublicKey: string
  vmSize: string
  asn: int
  spokePrefixes: string[]
  remotePrefixes: string[]
  nodes: { *: edgeProfile }
}
param region regionalProfile
param tags object = {}

var hubParts = split(region.routeServerId, '/')
var vaultParts = split(region.vaultId, '/')
var edges = items(region.nodes)
var zones = map(edges, entry => entry.value.zone)
var addresses = map(edges, entry => entry.value.routerIp)
var routes = concat(region.remotePrefixes,region.spokePrefixes)
var privateAsn = (region.asn >= 64512 && region.asn <= 65534 || region.asn >= 4200000000 && region.asn <= 4294967294) && region.asn != 65515
var validPair = length(edges) == 2 && length(filter(edges, e => e.value.standby)) == 1 && length(union(zones,zones)) == 2 && length(union(addresses,addresses)) == 2
var routePolicy = !empty(region.spokePrefixes) && !empty(region.remotePrefixes) && empty(filter(routes, r => endsWith(r, '/0')))
var tagSet = union({ Environment: 'dev', Workload: 'routed-edge', Owner: 'network-team', ManagedBy: 'Bicep', CostCenter: 'unassigned', DataClassification: 'Internal' }, tags)
resource server 'Microsoft.Network/virtualHubs@2023-11-01' existing = {
  name: last(hubParts)
  scope: resourceGroup(hubParts[2],hubParts[4])
}

resource identities 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = [for edge in edges: {
  name: '${region.name}-${edge.key}'
  location: region.region
  tags: tagSet
}]

module grants 'secrets.bicep' = [for (edge,i) in edges: {
  scope: resourceGroup(vaultParts[2],vaultParts[4])
  name: 'keys-${region.name}-${edge.key}'
  params: {
    vaultName: last(vaultParts)
    identityId: identities[i].id
    principalId: identities[i].properties.principalId
    secretNames: union(map(edge.value.tunnels, t => last(split(t.secret_uri, '/'))),[])
  }
}]

module nodes 'node.bicep' = [for (edge,i) in edges: {
  name: validPair && privateAsn && routePolicy ? 'nva-${edge.key}' : fail('Use two separate zonal edges, one standby, a private ASN and explicit non-default prefixes.')
  params: {
    name: '${region.name}-${edge.key}'
    region: region
    edge: edge.value
    azurePeers: server.properties.virtualRouterIps
    identityId: identities[i].id
    clientId: identities[i].properties.clientId
    tags: tagSet
  }
  dependsOn: [grants[i]]
}]

module peers 'peers.bicep' = {
  name: 'peers-${region.name}'
  scope: resourceGroup(hubParts[2],hubParts[4])
  params: {
    routeServerName: server.name
    name: region.name
    nodes: region.nodes
    asn: region.asn
  }
  dependsOn: [nodes]
}
