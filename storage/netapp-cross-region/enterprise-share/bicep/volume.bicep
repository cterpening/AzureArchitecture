param account string
param pool string
param volume string
param location string
param subnetId string
param quotaGiB int
param tags object
param logAnalyticsWorkspaceId string?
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
  tags: tags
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

resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (logAnalyticsWorkspaceId != null) {
  scope: share
  name: 'enterprise-share-volume-metrics'
  properties: {
    workspaceId: logAnalyticsWorkspaceId!
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output volumeId string = share.id
