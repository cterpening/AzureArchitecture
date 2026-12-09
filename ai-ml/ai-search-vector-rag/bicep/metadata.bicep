param storageName string
param searchPrincipal string
resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = { parent: storage, name: 'default' }
resource documents 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobs
  name: 'metadata-documents'
  properties: { publicAccess: 'None' }
}
resource tables 'Microsoft.Storage/storageAccounts/tableServices@2023-01-01' existing = { parent: storage, name: 'default' }
resource metadata 'Microsoft.Storage/storageAccounts/tableServices/tables@2023-01-01' = {
  parent: tables
  name: 'DocumentMetadata'
}
var tableReader = '76199698-9eea-4c19-bc75-cec21354c6b6'
var blobReader = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
resource readTable 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(metadata.id, searchPrincipal, tableReader)
  scope: metadata
  properties: { principalId: searchPrincipal, principalType: 'ServicePrincipal', roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', tableReader) }
}
resource readDocuments 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(documents.id, searchPrincipal, blobReader)
  scope: documents
  properties: { principalId: searchPrincipal, principalType: 'ServicePrincipal', roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobReader) }
}
