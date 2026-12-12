targetScope = 'resourceGroup'
param storageAccountName string
param backupWriterObjectId string
param restoreReaderObjectId string

resource account 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageAccountName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = { parent: account, name: 'default' }
resource pilot 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobs
  name: 'skytap-power-pilot'
  properties: { publicAccess: 'None' }
}
var writerRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
var readerRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
resource sender 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(pilot.id, backupWriterObjectId, writerRole)
  scope: pilot
  properties: { principalId: backupWriterObjectId, roleDefinitionId: writerRole }
}
resource reader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(pilot.id, restoreReaderObjectId, readerRole)
  scope: pilot
  properties: {
    principalId: toLower(backupWriterObjectId) != toLower(restoreReaderObjectId) ? restoreReaderObjectId : fail('Use separate backup and restore identities.')
    roleDefinitionId: readerRole
  }
}
output containerScope string = pilot.id
