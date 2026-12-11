@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'storage-team@example.com'
@description('Cost center')
param costCenter string = 'CC-STG-001'

@description('disabled preserves the original deployment. prepareIdentity provisions the sync identity and its storage roles. enabled also activates identity authorization and binds the share.')
param cloudEndpointMode 'disabled' | 'prepareIdentity' | 'enabled' = 'disabled'

@description('Use the existing endpoint name when adopting an endpoint for this share.')
param cloudEndpointName string = 'cloud-endpoint'

type privateNetworkConfig = {
  subnetId: string
  fileZoneId: string
  syncZoneId: string
  restrictPublicAccess: bool?
}

@description('Existing same-region endpoint subnet and linked private DNS zone IDs. Set restrictPublicAccess after verifying the private routes.')
param privateNetwork privateNetworkConfig?

var restrictPublicAccess = privateNetwork.?restrictPublicAccess ?? false

var tags = {
  Environment: environment
  Workload: 'file-sync'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'stfilesync${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    ...(privateNetwork != null ? {
      networkAcls: {
        defaultAction: restrictPublicAccess ? 'Deny' : 'Allow'
        bypass: 'AzureServices'
      }
    } : {})
  }
}

resource fileService 'Microsoft.Storage/storageAccounts/fileServices@2023-01-01' existing = {
  parent: storageAccount
  name: 'default'
}

resource fileShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-01-01' = {
  parent: fileService
  name: 'share-sync'
  properties: {
    shareQuota: 50
  }
}

resource storageSync 'Microsoft.StorageSync/storageSyncServices@2025-12-01' = {
  name: 'storagesync-${environment}'
  location: location
  tags: tags
  identity: cloudEndpointMode != 'disabled' ? { type: 'SystemAssigned' } : null
  properties: {
    incomingTrafficPolicy: restrictPublicAccess ? 'AllowVirtualNetworksOnly' : 'AllowAllTraffic'
    ...(cloudEndpointMode == 'enabled' ? { useIdentity: true } : {})
  }
}

resource syncGroup 'Microsoft.StorageSync/storageSyncServices/syncGroups@2022-06-01' = {
  parent: storageSync
  name: 'sync-group-main'
  properties: {}
}

module endpointAccess './endpoint-access.bicep' = if (cloudEndpointMode != 'disabled') {
  name: 'file-sync-access-${uniqueString(storageSync.id, fileShare.id)}'
  params: {
    accountName: storageAccount.name
    shareName: fileShare.name
    syncPrincipalId: storageSync.identity.principalId
  }
}

resource cloudEndpoint 'Microsoft.StorageSync/storageSyncServices/syncGroups/cloudEndpoints@2025-12-01' = if (cloudEndpointMode == 'enabled') {
  parent: syncGroup
  name: cloudEndpointName
  properties: {
    azureFileShareName: fileShare.name
    storageAccountResourceId: storageAccount.id
    storageAccountTenantId: tenant().tenantId
  }
  dependsOn: [endpointAccess]
}

output storageSyncId string = storageSync.id

var targets = [
  { key: 'file', id: storageAccount.id, group: 'file', zoneId: privateNetwork.?fileZoneId }
  { key: 'sync', id: storageSync.id, group: 'Afs', zoneId: privateNetwork.?syncZoneId }
]

module privateEndpoints './private-endpoint.bicep' = [for target in targets: if (privateNetwork != null) {
  name: 'pe-filesync-${environment}-${target.key}'
  params: {
    endpointName: 'pe-filesync-${environment}-${target.key}'
    location: location
    tags: tags
    subnetId: privateNetwork!.subnetId
    targetId: target.id
    groupId: target.group
    zoneId: target.zoneId!
  }
}]
