param assetName string
param sourceName string
param searchName string
param searchPrincipal string
param readerPrincipal string
param location string
param tags object

resource source 'Microsoft.Storage/storageAccounts@2023-01-01' existing = { name: sourceName }
resource search 'Microsoft.Search/searchServices@2025-05-01' existing = { name: searchName }
resource assets 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: assetName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: { allowBlobPublicAccess: false, minimumTlsVersion: 'TLS1_2', supportsHttpsTrafficOnly: true }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = { name: 'default', parent: assets }
resource images 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: 'image-assets'
  parent: blobs
  properties: { publicAccess: 'None' }
}
var storageReader = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
var storageWriter = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
var indexReader = '1407120a-92aa-4202-b7e9-c0e197c71c8f'
resource sourceReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(source.id, searchPrincipal, storageReader)
  scope: source
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageReader), principalId: searchPrincipal, principalType: 'ServicePrincipal' }
}
resource projectionWriter 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(assets.id, searchPrincipal, storageWriter)
  scope: assets
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageWriter), principalId: searchPrincipal, principalType: 'ServicePrincipal' }
}
resource imageReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(assets.id, readerPrincipal, storageReader)
  scope: assets
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageReader), principalId: readerPrincipal }
}
resource searchReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(search.id, readerPrincipal, indexReader)
  scope: search
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', indexReader), principalId: readerPrincipal }
}
output assetId string = assets.id
output endpoint string = assets.properties.primaryEndpoints.blob
