param accountName string
param principalId string
param location string
param tags object
param lifecycleAccountName string

resource archive 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: accountName != lifecycleAccountName ? accountName : fail('Use a separate mainframe archive account.')
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_GRS' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
  }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: archive
  name: 'default'
  properties: {
    isVersioningEnabled: true
    deleteRetentionPolicy: { enabled: true, days: 30 }
    containerDeleteRetentionPolicy: { enabled: true, days: 30 }
  }
}
var names = ['mainframe-raw', 'mainframe-records']
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [for name in names: {
  parent: blobs
  name: name
  properties: { publicAccess: 'None' }
}]
var role = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
resource writers 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (name, i) in names: {
  scope: containers[i]
  name: guid(containers[i].id, principalId, role)
  properties: { principalId: principalId, principalType: 'ServicePrincipal', roleDefinitionId: role }
}]
