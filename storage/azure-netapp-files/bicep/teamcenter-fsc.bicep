@export()
@sealed()
type TeamcenterFsc = {
  resourceGroup: string
  account: string
  location: string
  subnetId: string
  @minLength(2)
  @maxLength(36)
  prefix: string
  primaryZone: '1' | '2' | '3'
  replicaZone: '1' | '2' | '3'
  primaryPool: string
  replicaPool: string
  @minValue(100)
  @maxValue(102400)
  quotaGiB: int
}

param settings TeamcenterFsc
param tags object
resource primaryPool 'Microsoft.NetApp/netAppAccounts/capacityPools@2025-01-01' existing = { name: '${settings.account}/${settings.primaryPool}' }
resource replicaPool 'Microsoft.NetApp/netAppAccounts/capacityPools@2025-01-01' existing = { name: '${settings.account}/${settings.replicaPool}' }

var common = {
  subnetId: settings.subnetId
  serviceLevel: 'Premium'
  usageThreshold: settings.quotaGiB * 1073741824
  networkFeatures: 'Standard'
  protocolTypes: ['CIFS']
  securityStyle: 'ntfs'
  smbEncryption: true
}
resource source 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01' = {
  parent: primaryPool
  name: '${settings.prefix}-primary'
  location: settings.location
  zones: [settings.primaryZone]
  tags: tags
  properties: { ...common, creationToken: '${settings.prefix}-primary' }
}
resource destination 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01' = {
  parent: replicaPool
  name: '${settings.prefix}-replica'
  location: settings.location
  zones: [settings.primaryZone != settings.replicaZone ? settings.replicaZone : fail('Use distinct availability zones within this region.')]
  tags: tags
  properties: {
    ...common
    creationToken: '${settings.prefix}-replica'
    volumeType: 'DataProtection'
    dataProtection: {
      replication: {
        endpointType: 'dst'
        remoteVolumeResourceId: source.id
        replicationSchedule: '_10minutely'
      }
    }
  }
}
output volumeIds object = { primary: source.id, replica: destination.id }
