param account string
param pool string
param volume string
param location string
param subnetId string
param quotaGiB int
type replicaSettings = {
  sourceId: string
  schedule: '10minutes' | 'hourly' | 'daily'
}
param replica replicaSettings?

resource existingPool 'Microsoft.NetApp/netAppAccounts/capacityPools@2025-01-01' existing = {
  name: '${account}/${pool}'
}

resource share 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01' = {
  parent: existingPool
  name: volume
  location: location
  properties: {
    creationToken: volume
    subnetId: subnetId
    serviceLevel: 'Premium'
    networkFeatures: 'Standard'
    usageThreshold: quotaGiB * 1073741824
    protocolTypes: ['CIFS']
    securityStyle: 'ntfs'
    ...(replica != null ? {
      volumeType: 'DataProtection'
      dataProtection: {
        replication: {
          endpointType: 'dst'
          remoteVolumeResourceId: replica!.sourceId
          replicationSchedule: replica!.schedule == '10minutes' ? '_10minutely' : replica!.schedule
        }
      }
    } : {})
  }
}

output volumeId string = share.id
