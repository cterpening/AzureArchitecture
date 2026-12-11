@export()
@sealed()
type SqlServerLayout = {
  resourceGroup: string
  account: string
  pool: string
  location: string
  zone: '1' | '2' | '3'
  subnetId: string
  @minLength(2)
  @maxLength(36)
  prefix: string
  @minValue(50)
  @maxValue(102400)
  dataGiB: int
  @minValue(50)
  @maxValue(102400)
  logGiB: int
}

param layout SqlServerLayout
param tags object

resource pool 'Microsoft.NetApp/netAppAccounts/capacityPools@2025-01-01' existing = {
  name: '${layout.account}/${layout.pool}'
}
var volumes = [
  { purpose: 'data', gib: layout.dataGiB }
  { purpose: 'log', gib: layout.logGiB }
]
resource shares 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01' = [for vol in volumes: {
  parent: pool
  name: '${layout.prefix}-${vol.purpose}'
  location: layout.location
  zones: [layout.zone]
  tags: tags
  properties: {
    creationToken: '${layout.prefix}-${vol.purpose}'
    usageThreshold: vol.gib * 1073741824
    serviceLevel: 'Premium'
    subnetId: layout.subnetId
    networkFeatures: 'Standard'
    protocolTypes: ['CIFS']
    securityStyle: 'ntfs'
    smbContinuouslyAvailable: true
  }
}]
output volumeIds object = { data: shares[0].id, log: shares[1].id }
