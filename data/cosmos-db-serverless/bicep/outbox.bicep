param accountName string
param databaseName string
param producerObjectId string
param location string
param tags object

var prefix = 'outbox${uniqueString(resourceGroup().id, accountName)}'
resource account 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = { name: accountName }
resource db 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-11-15' existing = { parent: account, name: databaseName }
var specs = [
  { name: 'contact-events', partition: '/contactId' }
  { name: 'outbox-leases', partition: '/id' }
  { name: 'contact-views', partition: '/contactId' }
]
resource stores 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-11-15' = [for spec in specs: {
  parent: db
  name: spec.name
  properties: {
    resource: {
      id: spec.name
      partitionKey: { kind: 'Hash', version: 2, paths: [spec.partition] }
      ...(spec.name == 'contact-events' ? { defaultTtl: -1 } : {})
    }
  }
}]

resource bus 'Microsoft.ServiceBus/namespaces@2024-01-01' = {
  name: '${prefix}-bus'
  location: location
  tags: tags
  sku: { name: 'Standard', tier: 'Standard' }
  properties: { disableLocalAuth: true, minimumTlsVersion: '1.2' }
}
resource topic 'Microsoft.ServiceBus/namespaces/topics@2024-01-01' = {
  parent: bus
  name: 'contact-events'
  properties: {
    requiresDuplicateDetection: true
    duplicateDetectionHistoryTimeWindow: 'PT10M'
    defaultMessageTimeToLive: 'P14D'
  }
}
resource sub 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2024-01-01' = {
  parent: topic
  name: 'contact-view'
  properties: {
    requiresSession: true
    maxDeliveryCount: 10
    defaultMessageTimeToLive: 'P14D'
    deadLetteringOnMessageExpiration: true
  }
}
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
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
  }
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
  kind: 'functionapp,linux'
  tags: tags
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
        { name: 'AzureWebJobsStorage__accountName', value: storage.name }
        { name: 'COSMOS__accountEndpoint', value: account.properties.documentEndpoint }
        { name: 'BUS__fullyQualifiedNamespace', value: '${bus.name}.servicebus.windows.net' }
        { name: 'DATABASE', value: db.name }
        { name: 'ENABLE_ORYX_BUILD', value: 'true' }
        { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
      ]
    }
  }
}
var grants = [
  { store: 0, suffix: '1', producer: false }
  { store: 0, suffix: '2', producer: true }
  { store: 1, suffix: '2', producer: false }
  { store: 2, suffix: '2', producer: false }
]
resource cosmosRoles 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = [for grant in grants: {
  parent: account
  name: guid(account.id, stores[grant.store].id, grant.producer ? producerObjectId : worker.id, grant.suffix)
  properties: {
    roleDefinitionId: '${account.id}/sqlRoleDefinitions/00000000-0000-0000-0000-00000000000${grant.suffix}'
    scope: '${account.id}/dbs/${db.name}/colls/${stores[grant.store].name}'
    principalId: grant.producer ? producerObjectId : worker.identity.principalId
  }
}]
var senderRole = '69a216fc-b8fb-44d8-bc22-1f3c2cd27a39'
var receiverRole = '4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0'
var hostRole = 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
resource send 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: topic
  name: guid(worker.id, topic.id, senderRole)
  properties: {
    principalType: 'ServicePrincipal'
    principalId: worker.identity.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', senderRole)
  }
}
resource receive 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: sub
  name: guid(worker.id, sub.id, receiverRole)
  properties: {
    principalType: 'ServicePrincipal'
    principalId: worker.identity.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', receiverRole)
  }
}
resource host 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: storage
  name: guid(worker.id, storage.id, hostRole)
  properties: {
    principalType: 'ServicePrincipal'
    principalId: worker.identity.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', hostRole)
  }
}
output workerName string = worker.name
