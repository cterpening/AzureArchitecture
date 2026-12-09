param appPrincipal string
param searchName string
param storageName string
param exportContainerName string
param openaiName string
param cosmosName string
param safetyName string

resource search 'Microsoft.Search/searchServices@2023-11-01' existing = { name: searchName }
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = { parent: storage, name: 'default' }
resource generated 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' existing = if (!empty(exportContainerName)) {
  parent: blobs
  name: exportContainerName
}
resource exportWriter 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(exportContainerName)) {
  scope: generated!
  name: guid(generated!.id, appPrincipal, 'document-export-writer')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
    principalId: appPrincipal
    principalType: 'ServicePrincipal'
  }
}
resource openai 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = { name: openaiName }
resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-05-15' existing = { name: cosmosName }
resource safety 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = { name: safetyName }

var openaiUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd')
var searchReader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '1407120a-92aa-4202-b7e9-c0e197c71c8f')
var blobReader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
var cognitiveUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a97b65f3-24c7-4388-baec-2e87135dc908')

resource chatInference 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: openai
  name: guid(openai.id, appPrincipal, openaiUser)
  properties: { roleDefinitionId: openaiUser, principalId: appPrincipal, principalType: 'ServicePrincipal' }
}
resource chatSearch 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: search
  name: guid(search.id, appPrincipal, searchReader)
  properties: { roleDefinitionId: searchReader, principalId: appPrincipal, principalType: 'ServicePrincipal' }
}
resource chatHistory 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-05-15' = {
  parent: cosmos
  name: guid(cosmos.id, appPrincipal, 'ChatHistory-data-contributor')
  properties: {
    roleDefinitionId: '${cosmos.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002'
    principalId: appPrincipal
    scope: '${cosmos.id}/dbs/ChatHistory'
  }
}
resource searchDocuments 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: storage
  name: guid(storage.id, search.id, blobReader)
  properties: { roleDefinitionId: blobReader, principalId: search.identity.principalId, principalType: 'ServicePrincipal' }
}
resource searchEmbeddings 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: openai
  name: guid(openai.id, search.id, openaiUser)
  properties: { roleDefinitionId: openaiUser, principalId: search.identity.principalId, principalType: 'ServicePrincipal' }
}
resource chatSafety 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(safetyName)) {
  scope: safety
  name: guid(safety.id, appPrincipal, cognitiveUser)
  properties: { roleDefinitionId: cognitiveUser, principalId: appPrincipal, principalType: 'ServicePrincipal' }
}
