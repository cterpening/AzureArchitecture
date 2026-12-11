param location string
param tags object
param storageName string
param connectorName string
param readerObjectId string

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}
resource publication 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobs
  name: 'smb-reporting'
  properties: { publicAccess: 'None' }
}
resource writer 'Microsoft.Databricks/accessConnectors@2023-05-01' = {
  name: connectorName
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {}
}
var readerRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
var writerRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
var delegatorRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'db58b8e5-c6ad-4a2a-8342-4190687cbf4a')
resource writerDelegation 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, delegatorRole, writer.id)
  scope: storage
  properties: { roleDefinitionId: delegatorRole, principalId: writer.identity.principalId, principalType: 'ServicePrincipal' }
}
resource readerGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(publication.id, readerRole, readerObjectId)
  scope: publication
  properties: { roleDefinitionId: readerRole, principalId: readerObjectId, principalType: 'ServicePrincipal' }
}
resource writerGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(publication.id, writerRole, writer.id)
  scope: publication
  properties: { roleDefinitionId: writerRole, principalId: writer.identity.principalId, principalType: 'ServicePrincipal' }
}
