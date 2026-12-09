param zoneName string
param recordName string
param selectedTarget string
param tags object

resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  name: zoneName
}

resource alias 'Microsoft.Network/privateDnsZones/CNAME@2024-06-01' = {
  parent: zone
  name: recordName
  properties: {
    metadata: tags
    ttl: 30
    cnameRecord: { cname: selectedTarget }
  }
}
