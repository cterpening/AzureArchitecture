param config object
param slot string
param desktopGroupId string
param privateFileZoneId string
param domainName string
param domainGuid string
param tags object
param logAnalyticsWorkspaceId string

resource pool 'Microsoft.DesktopVirtualization/hostPools@2024-04-03' = {
  name: 'hp-avd-${slot}'
  location: config.location
  tags: tags
  properties: {
    hostPoolType: 'Pooled'
    loadBalancerType: 'BreadthFirst'
    preferredAppGroupType: 'Desktop'
    maxSessionLimit: 10
  }
}
resource desktop 'Microsoft.DesktopVirtualization/applicationGroups@2024-04-03' = {
  name: 'dag-avd-${slot}'
  location: config.location
  tags: tags
  properties: { hostPoolArmPath: pool.id, applicationGroupType: 'Desktop', friendlyName: 'Recovery desktop' }
}
resource workspace 'Microsoft.DesktopVirtualization/workspaces@2024-04-03' = {
  name: 'ws-avd-${slot}'
  location: config.location
  tags: tags
  properties: { applicationGroupReferences: [desktop.id], friendlyName: 'Desktop ${slot}' }
}
resource account 'Microsoft.Storage/storageAccounts@2024-01-01' = {
  name: config.storageAccount
  location: config.location
  tags: tags
  kind: 'FileStorage'
  sku: { name: 'Premium_LRS' }
  properties: {
    publicNetworkAccess: 'Disabled'
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    azureFilesIdentityBasedAuthentication: {
      directoryServiceOptions: 'AADKERB'
      activeDirectoryProperties: { domainName: domainName, domainGuid: domainGuid }
    }
  }
}
resource files 'Microsoft.Storage/storageAccounts/fileServices@2024-01-01' existing = {
  parent: account
  name: 'default'
}
resource share 'Microsoft.Storage/storageAccounts/fileServices/shares@2024-01-01' = {
  parent: files
  name: 'profiles'
  properties: { enabledProtocols: 'SMB', shareQuota: 100 }
}
var shareRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '0c867c2a-1d8c-454a-a3db-ab2ea1bdc8bb')
resource profileAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: share
  name: guid(share.id, desktopGroupId, shareRole)
  properties: { principalId: desktopGroupId, roleDefinitionId: shareRole, principalType: 'Group' }
}
resource observer 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-avd-observer-${slot}'
  location: config.location
  tags: tags
}
var readerRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
resource observe 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: pool
  name: guid(pool.id, observer.id, readerRole)
  properties: { roleDefinitionId: readerRole, principalId: observer.properties.principalId, principalType: 'ServicePrincipal' }
}
resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: pool
  name: 'broker-health'
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [for category in ['Connection', 'Checkpoint', 'Management', 'Error']: { category: category, enabled: true }]
  }
}
resource endpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-profiles-${slot}'
  location: config.location
  tags: tags
  properties: {
    subnet: { id: config.subnetId }
    privateLinkServiceConnections: [{
      name: 'profiles'
      properties: { privateLinkServiceId: account.id, groupIds: ['file'] }
    }]
  }
}
resource dns 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: endpoint
  name: 'default'
  properties: { privateDnsZoneConfigs: [{ name: 'files', properties: { privateDnsZoneId: privateFileZoneId } }] }
}
