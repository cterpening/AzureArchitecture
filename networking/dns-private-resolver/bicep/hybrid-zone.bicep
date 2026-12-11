param zoneName string
param recordName string
param ipv4Address string
param resolverVnetId string
param workloadVnetId string
param tags object

resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: zoneName
  location: 'global'
  tags: tags
}

resource record 'Microsoft.Network/privateDnsZones/A@2024-06-01' = {
  parent: zone
  name: recordName
  properties: {
    ttl: 300
    aRecords: [{ ipv4Address: ipv4Address }]
  }
}

var networks = { resolver: resolverVnetId, workload: workloadVnetId }
resource links 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = [for network in items(networks): {
  parent: zone
  name: network.key
  location: 'global'
  tags: tags
  properties: {
    registrationEnabled: false
    virtualNetwork: { id: network.value }
  }
}]
