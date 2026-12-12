import { siteConfig } from './types.bicep'
param site siteConfig
param tags object

resource account 'Microsoft.NetApp/netAppAccounts@2025-01-01' = {
  name: 'anf-${toLower(site.sid)}-${site.tier}'
  location: site.location
  identity: { type: 'SystemAssigned' }
  tags: tags
  properties: {}
}
resource pool 'Microsoft.NetApp/netAppAccounts/capacityPools@2025-01-01' = {
  parent: account
  name: 'premium'
  location: site.location
  tags: tags
  properties: {
    serviceLevel: 'Premium'
    size: 4398046511104
  }
}
var exportName = 'sapmnt-${toLower(site.sid)}'
resource share 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01' = {
  parent: pool
  name: exportName
  location: site.location
  tags: tags
  properties: {
    creationToken: exportName
    subnetId: '${site.vnet_id}/subnets/snet-anf'
    serviceLevel: 'Premium'
    networkFeatures: 'Standard'
    usageThreshold: 107374182400
    protocolTypes: ['NFSv4.1']
    exportPolicy: {
      rules: [{
        ruleIndex: 1
        allowedClients: site.app_cidr
        nfsv41: true
        unixReadWrite: true
        unixReadOnly: false
        hasRootAccess: true
      }]
    }
    ...(site.?replication_source != null ? {
      volumeType: 'DataProtection'
      dataProtection: {
        replication: {
          endpointType: 'dst'
          remoteVolumeResourceId: site.replication_source!.id
          replicationSchedule: '_10minutely'
        }
      }
    } : {})
  }
}
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: share
  name: 'sapmnt-metrics'
  properties: {
    workspaceId: site.workspace_id
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}
output volumeId string = share.id
