param prefix string
param location string
param tags object
param analysisAccount string
param settings object

var email = settings.trustedSender
var validSender = length(split(email, '@')) == 2 && !empty(first(split(email, '@'))) && contains(last(split(email, '@')), '.') && !contains(email, ',') && !contains(email, ';') && !contains(email, ' ')
var sender = validSender ? email : fail('Provide exactly one trusted sender email address.')
var model = settings.?modelId ?? 'prebuilt-invoice'

resource ai 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = { name: analysisAccount }
resource lake 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: prefix
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowSharedKeyAccess: false
    allowBlobPublicAccess: false
    isHnsEnabled: true
  }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = { parent: lake, name: 'default' }
var containerNames = ['pdf-inbox', 'pdf-pages', 'pdf-results']
resource stores 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [for name in containerNames: {
  parent: blobs
  name: name
  properties: { publicAccess: 'None' }
}]
resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' = {
  name: '${prefix}-db'
  location: location
  kind: 'GlobalDocumentDB'
  tags: tags
  properties: {
    databaseAccountOfferType: 'Standard'
    capabilities: [{ name: 'EnableServerless' }]
    consistencyPolicy: { defaultConsistencyLevel: 'Session' }
    disableLocalAuth: true
    locations: [{ locationName: location, failoverPriority: 0 }]
  }
}
resource db 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-11-15' = {
  parent: cosmos
  name: 'forms'
  properties: { resource: { id: 'forms' } }
}
resource pages 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-11-15' = {
  parent: db
  name: 'pages'
  properties: { resource: { id: 'pages', partitionKey: { paths: ['/documentId'], kind: 'Hash', version: 2 } } }
}
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${prefix}-plan'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: 'S1', tier: 'Standard', capacity: 1 }
  properties: { reserved: true }
}
resource worker 'Microsoft.Web/sites@2023-12-01' = {
  name: '${prefix}-worker'
  location: location
  tags: tags
  kind: 'functionapp,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      linuxFxVersion: 'PYTHON|3.12'
      appSettings: [
        { name: 'FUNCTIONS_EXTENSION_VERSION', value: '~4' }
        { name: 'FUNCTIONS_WORKER_RUNTIME', value: 'python' }
        { name: 'AzureWebJobsStorage__accountName', value: lake.name }
        { name: 'FORMS_BLOB_URL', value: lake.properties.primaryEndpoints.blob }
        { name: 'FORMS_COSMOS_URL', value: cosmos.properties.documentEndpoint }
        { name: 'DI_ENDPOINT', value: ai.properties.endpoint }
        { name: 'DI_MODEL', value: model }
        { name: 'ENABLE_ORYX_BUILD', value: 'true' }
        { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
      ]
    }
  }
}
var hostRoleIds = [
  'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
  '974c5e8b-45b9-4653-ba55-5f855dd0fb88'
  '17d1049b-9a84-46fb-8f53-869881c3d3ab'
]
resource hostGrants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for role in hostRoleIds: {
  scope: lake
  name: guid(lake.id, worker.id, role)
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', role), principalType: 'ServicePrincipal', principalId: worker.identity.principalId }
}]
var cognitiveUser = 'a97b65f3-24c7-4388-baec-2e87135dc908'
resource analyzeGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: ai
  name: guid(ai.id, worker.id, cognitiveUser)
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', cognitiveUser), principalType: 'ServicePrincipal', principalId: worker.identity.principalId }
}
resource writer 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = {
  parent: cosmos
  name: guid(cosmos.id, worker.id, 'pages')
  properties: {
    roleDefinitionId: '${cosmos.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002'
    scope: '${cosmos.id}/dbs/forms/colls/${pages.name}'
    principalId: worker.identity.principalId
  }
}
resource intake 'Microsoft.Logic/workflows@2019-05-01' = {
  name: '${prefix}-intake'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    state: (settings.?startIntake ?? false) ? 'Enabled' : 'Disabled'
    definition: loadJsonContent('../workflows/mail-intake.json')
    parameters: {
      '$connections': {
        value: {
          office365: {
            connectionName: settings.connectionName
            connectionId: resourceId('Microsoft.Web/connections', settings.connectionName)
            id: subscriptionResourceId('Microsoft.Web/locations/managedApis', location, 'office365')
          }
        }
      }
      trustedSender: { value: sender }
      blobEndpoint: { value: lake.properties.primaryEndpoints.blob }
    }
  }
}
var inboxWriter = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
resource mailGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: stores[0]
  name: guid(stores[0].id, intake.id, inboxWriter)
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', inboxWriter), principalType: 'ServicePrincipal', principalId: intake.identity.principalId }
}

output functionName string = worker.name
