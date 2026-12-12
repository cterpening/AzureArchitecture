param accountName string
param principalId string
param readerRoleId string

resource account 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: accountName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = { name: 'default', parent: account }
resource data 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' existing = { name: 'pilot', parent: blobs }
resource assignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(data.id, principalId, readerRoleId)
  scope: data
  properties: { principalId: principalId, roleDefinitionId: readerRoleId, principalType: 'ServicePrincipal' }
}
