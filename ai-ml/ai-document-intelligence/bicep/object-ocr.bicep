param accountName string
param sourceStorageName string
param readerId string
param location string
param tags object

resource account 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = { name: accountName }
resource host 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'stobj${uniqueString(resourceGroup().id, sourceStorageName)}'
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: { minimumTlsVersion: 'TLS1_2', allowBlobPublicAccess: false, supportsHttpsTrafficOnly: true }
}
resource plan 'Microsoft.Web/serverfarms@2024-11-01' = {
  name: 'asp-obj-${accountName}'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: 'B1', tier: 'Basic', capacity: 1 }
  properties: { reserved: true }
}
resource worker 'Microsoft.Web/sites@2024-11-01' = {
  name: 'fn-obj-${accountName}'
  location: location
  tags: tags
  kind: 'functionapp,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'Python|3.12'
      alwaysOn: true
      minTlsVersion: '1.2'
      appSettings: [
        { name: 'FUNCTIONS_WORKER_RUNTIME', value: 'python' }
        { name: 'FUNCTIONS_EXTENSION_VERSION', value: '~4' }
        { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
        { name: 'ENABLE_ORYX_BUILD', value: 'true' }
        { name: 'AzureWebJobsStorage', value: 'DefaultEndpointsProtocol=https;AccountName=${host.name};AccountKey=${host.listKeys().keys[0].value};EndpointSuffix=${environment().suffixes.storage}' }
      ]
    }
  }
}
var role = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a97b65f3-24c7-4388-baec-2e87135dc908')
resource reader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(account.id, readerId, role)
  scope: account
  properties: { roleDefinitionId: role, principalId: readerId }
}
output url string = 'https://${worker.properties.defaultHostName}/api/match'
