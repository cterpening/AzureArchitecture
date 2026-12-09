param accountName string
param location string
param tags object
param principalId string
param functionId string

resource lake 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: accountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
  }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  name: 'default'
  parent: lake
}
var names = ['measurements', 'scores']
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [for name in names: {
  name: name
  parent: blobs
  properties: { publicAccess: 'None' }
}]
var contributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
resource grants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (name, i) in names: {
  name: guid(containers[i].id, functionId, contributor)
  scope: containers[i]
  properties: {
    principalType: 'ServicePrincipal'
    principalId: principalId
    roleDefinitionId: contributor
  }
}]
