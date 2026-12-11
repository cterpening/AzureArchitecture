@minLength(1)
param circuitName string
@minLength(1)
param serviceProviderName string
@description('Carrier peering site from the carrier offering.')
@minLength(1)
param peeringLocation string
@minValue(1)
param bandwidthMbps int
@description('Existing Log Analytics workspace for route-change logs and circuit metrics.')
param logAnalyticsWorkspaceId string
param tags object = {}

var resourceTags = union({
  Environment: 'dev'
  Workload: 'expressroute-private-peering'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)

type PrivatePeering = {
  gatewayResourceGroup: string
  gatewayName: string
  gatewayLocation: string
  interfaceCidr: string
  @minValue(1)
  @maxValue(4094)
  vlanId: int
  @minValue(1)
  @maxValue(4294967294)
  customerAsn: int
}

@description('Set after provisioning by the carrier. The gateway and circuit must share a subscription.')
param privatePeering PrivatePeering?

var active = privatePeering != null
var linkPrefix = active ? parseCidr(privatePeering!.interfaceCidr) : null
var block = !active || (linkPrefix!.cidr == 29 && contains(linkPrefix!.network, '.') && '${linkPrefix!.network}/29' == privatePeering!.interfaceCidr)
  ? privatePeering.?interfaceCidr
  : fail('Supply a canonical IPv4 /29 for the two private peering links.')

resource circuit 'Microsoft.Network/expressRouteCircuits@2024-05-01' = {
  name: circuitName
  location: resourceGroup().location
  tags: resourceTags
  sku: { name: 'Standard_MeteredData', tier: 'Standard', family: 'MeteredData' }
  properties: {
    allowClassicOperations: false
    serviceProviderProperties: {
      serviceProviderName: serviceProviderName
      peeringLocation: peeringLocation
      bandwidthInMbps: bandwidthMbps
    }
  }
}

resource gateway 'Microsoft.Network/virtualNetworkGateways@2024-05-01' existing = if (active) {
  scope: resourceGroup(privatePeering!.gatewayResourceGroup)
  name: privatePeering!.gatewayName
}

resource peering 'Microsoft.Network/expressRouteCircuits/peerings@2024-05-01' = if (active) {
  parent: circuit
  name: 'AzurePrivatePeering'
  properties: {
    peeringType: 'AzurePrivatePeering'
    peerASN: privatePeering!.customerAsn != 12076 ? privatePeering!.customerAsn : fail('Supply a customer ASN distinct from Microsoft AS12076.')
    vlanId: privatePeering!.vlanId
    primaryPeerAddressPrefix: cidrSubnet(block!, 30, 0)
    secondaryPeerAddressPrefix: cidrSubnet(block!, 30, 1)
  }
}

resource connection 'Microsoft.Network/connections@2024-05-01' = if (active) {
  name: 'conn-${circuitName}'
  location: privatePeering!.gatewayLocation
  tags: resourceTags
  properties: {
    connectionType: 'ExpressRoute'
    // ARM accepts an ID-only gateway reference.
    #disable-next-line BCP035
    virtualNetworkGateway1: { id: gateway!.id }
    peer: { id: circuit.id }
  }
  dependsOn: [peering]
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: circuit
  name: 'circuit-routing'
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [{ category: 'PeeringRouteLog', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}

output deployedCircuitName string = circuit.name
