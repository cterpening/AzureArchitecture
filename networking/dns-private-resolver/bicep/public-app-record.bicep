param zoneName string
param label string
param endpoint string

resource zone 'Microsoft.Network/dnsZones@2018-05-01' existing = { name: zoneName }
resource publicRecord 'Microsoft.Network/dnsZones/CNAME@2018-05-01' = {
  parent: zone
  name: label
  properties: { TTL: 300, CNAMERecord: { cname: endpoint } }
}
