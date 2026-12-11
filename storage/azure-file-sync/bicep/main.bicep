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

@sealed()
type resourceAccessRule = {
  resourceId: string
  tenantId: string
}

@sealed()
type accessBaseline = {
  publicNetworkAccess: 'Enabled' | 'Disabled'
  defaultAction: 'Allow' | 'Deny'
  bypass: ('AzureServices' | 'Logging' | 'Metrics')[]
  ipRules: string[]
  subnetIds: string[]
  resourceAccessRules: resourceAccessRule[]
  incomingTrafficPolicy: 'AllowAllTraffic' | 'AllowVirtualNetworksOnly'
}

@sealed()
type privateNetworkConfig = {
  subnetId: string
  fileZoneId: string
  syncZoneId: string
  baseline: accessBaseline
  restrictPublicAccess: bool?
}

@description('Endpoint subnet, linked DNS zones and the current storage and sync service access policy. Set restrictPublicAccess after verifying the private routes.')
param privateNetwork privateNetworkConfig?

@sealed()
type smbGroups = {
  readers: string
  contributors: string
  aclAdmins: string
}

@sealed()
type joinedDomain = {
  domainName: string
  netBiosDomainName: string
  forestName: string
  domainGuid: string
  domainSid: string
  azureStorageSid: string
  samAccountName: string
  accountType: 'Computer' | 'User'
  groups: smbGroups
}

@description('Metadata from the joined AD DS storage identity and three synchronized Entra groups for share-level access.')
param adDs joinedDomain?

var restrictPublicAccess = privateNetwork.?restrictPublicAccess ?? false
var baseline = privateNetwork.?baseline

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
    ...(adDs != null ? {
      azureFilesIdentityBasedAuthentication: {
        directoryServiceOptions: 'AD'
        defaultSharePermission: 'None'
        activeDirectoryProperties: {
          domainName: adDs!.domainName
          netBiosDomainName: adDs!.netBiosDomainName
          forestName: adDs!.forestName
          domainGuid: adDs!.domainGuid
          domainSid: adDs!.domainSid
          azureStorageSid: adDs!.azureStorageSid
          samAccountName: adDs!.samAccountName
          accountType: adDs!.accountType
        }
      }
    } : {})
    ...(baseline != null ? {
      publicNetworkAccess: baseline!.publicNetworkAccess
      networkAcls: {
        defaultAction: restrictPublicAccess ? 'Deny' : baseline!.defaultAction
        bypass: empty(baseline!.bypass) ? 'None' : join(baseline!.bypass, ',')
        ipRules: map(restrictPublicAccess ? [] : baseline!.ipRules, ip => { value: ip, action: 'Allow' })
        virtualNetworkRules: map(restrictPublicAccess ? [] : baseline!.subnetIds, subnet => { id: subnet, action: 'Allow' })
        resourceAccessRules: baseline!.resourceAccessRules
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

module smbAccess './hybrid-access.bicep' = if (adDs != null) {
  name: 'smb-groups-${uniqueString(fileShare.id)}'
  params: {
    accountName: storageAccount.name
    shareName: fileShare.name
    groups: adDs!.groups
  }
}

resource storageSync 'Microsoft.StorageSync/storageSyncServices@2025-12-01' = {
  name: 'storagesync-${environment}'
  location: location
  tags: tags
  identity: cloudEndpointMode != 'disabled' ? { type: 'SystemAssigned' } : null
  properties: {
    incomingTrafficPolicy: restrictPublicAccess ? 'AllowVirtualNetworksOnly' : (baseline.?incomingTrafficPolicy ?? 'AllowAllTraffic')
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
