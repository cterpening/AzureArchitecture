param storageName string
param identityName string
param location string
param tags object

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = { parent: storage, name: 'default' }
var containers = ['ledger-input', 'ledger-control']
var roles = ['2a2b9908-6ea1-4ae2-8e65-a410df84e7d1', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe']
resource files 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = [for n in containers: {
  parent: blobs
  name: n
  properties: { publicAccess: 'None' }
}]
resource worker 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: tags
}
resource permissions 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (n, i) in containers: {
  scope: files[i]
  name: guid(files[i].id, worker.id, roles[i])
  properties: {
    principalId: worker.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles[i])
  }
}]
output identityId string = worker.id
output clientId string = worker.properties.clientId
