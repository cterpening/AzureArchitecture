param storageName string
param accountName string
param trainingPrincipal string
param modelId string
param location string
param tags object
var enabled = !empty(modelId)
var splitAt = lastIndexOf(modelId, '-v')
var key = splitAt > 0 ? take(modelId, splitAt) : ''
var ver = splitAt > 0 ? skip(modelId, splitAt + 2) : ''
var valid = length(key) > 0 && length(key) <= 41 && contains('abcdefghijklmnopqrstuvwxyz', take(key, 1)) && empty(filter(range(0, length(key)), i => !contains('abcdefghijklmnopqrstuvwxyz0123456789-', substring(key, i, 1)))) && length(ver) > 0 && length(ver) <= 6 && !startsWith(ver, '0') && empty(filter(range(0, length(ver)), i => !contains('0123456789', substring(ver, i, 1))))
var version = enabled && !valid ? fail('Supply a versioned model ID such as warehouse-v1.') : modelId
var reader = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
var writer = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
var inference = 'a97b65f3-24c7-4388-baec-2e87135dc908'

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' existing = { name: storageName }
resource account 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = { name: accountName }
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = { parent: storage, name: 'default' }
resource training 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'model-training'
  properties: { publicAccess: 'None' }
}
resource release 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'model-releases'
  properties: { publicAccess: 'None' }
}
resource source 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' existing = { parent: blobService, name: 'documents' }
resource results 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' existing = { parent: blobService, name: 'results' }
resource trainRead 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(training.id, account.id, reader)
  scope: training
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', reader), principalType: 'ServicePrincipal', principalId: trainingPrincipal }
}
resource host 'Microsoft.Storage/storageAccounts@2023-01-01' = if (enabled) {
  name: 'stform${uniqueString(storage.id)}'
  location: location
  kind: 'StorageV2'
  tags: tags
  sku: { name: 'Standard_LRS' }
  properties: { minimumTlsVersion: 'TLS1_2', allowBlobPublicAccess: false, supportsHttpsTrafficOnly: true }
}
resource plan 'Microsoft.Web/serverfarms@2024-11-01' = if (enabled) {
  name: 'asp-${accountName}'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: 'B1', tier: 'Basic', capacity: 1 }
  properties: { reserved: true }
}
resource worker 'Microsoft.Web/sites@2024-11-01' = if (enabled) {
  name: 'fn-${accountName}'
  kind: 'functionapp,linux'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan!.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'Python|3.12'
      alwaysOn: true
      minTlsVersion: '1.2'
      appSettings: [
        { name: 'FUNCTIONS_WORKER_RUNTIME', value: 'python' }
        { name: 'FUNCTIONS_EXTENSION_VERSION', value: '~4' }
        { name: 'AzureWebJobsStorage', value: 'DefaultEndpointsProtocol=https;AccountName=${host!.name};AccountKey=${host!.listKeys().keys[0].value};EndpointSuffix=${environment().suffixes.storage}' }
        { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
        { name: 'ENABLE_ORYX_BUILD', value: 'true' }
        { name: 'MODEL_ID', value: version }
        { name: 'BLOB_ENDPOINT', value: storage.properties.primaryEndpoints.blob }
        { name: 'DOCUMENT_ENDPOINT', value: account.properties.endpoint }
      ]
    }
  }
}
resource readSource 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enabled) {
  name: guid(source.id, worker!.id, reader)
  scope: source
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', reader), principalType: 'ServicePrincipal', principalId: worker!.identity.principalId }
}
resource readRelease 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enabled) {
  name: guid(release.id, worker!.id, reader)
  scope: release
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', reader), principalType: 'ServicePrincipal', principalId: worker!.identity.principalId }
}
resource writeResults 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enabled) {
  name: guid(results.id, worker!.id, writer)
  scope: results
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', writer), principalType: 'ServicePrincipal', principalId: worker!.identity.principalId }
}
resource callModel 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enabled) {
  name: guid(account.id, worker!.id, inference)
  scope: account
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', inference), principalType: 'ServicePrincipal', principalId: worker!.identity.principalId }
}
