param workspaceName string
param storageName string
param computePrincipalId string
param sourceName string = 'ordersource'
param resultsName string = 'orderresults'

resource workspace 'Microsoft.MachineLearningServices/workspaces@2024-10-01' existing = {
  name: workspaceName
}
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: storageName
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}
var stores = [
  { name: sourceName, role: '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1' }
  { name: resultsName, role: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe' }
]
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [for store in stores: {
  parent: blobs
  name: store.name
  properties: { publicAccess: 'None' }
}]
resource datastores 'Microsoft.MachineLearningServices/workspaces/datastores@2024-10-01' = [for (store, i) in stores: {
  parent: workspace
  name: store.name
  properties: {
    datastoreType: 'AzureDataLakeGen2'
    accountName: storage.name
    filesystem: containers[i].name
    credentials: { credentialsType: 'None' }
  }
}]
resource grants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (store, i) in stores: {
  name: guid(containers[i].id, computePrincipalId, store.role)
  scope: containers[i]
  properties: {
    principalId: computePrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', store.role)
  }
}]
