param location string
param secondaryLocation string
@maxLength(36)
param producerObjectId string
param startPurge bool = false
param accountName string
param databaseName string
param tags object

var prefix = 'arc${uniqueString(resourceGroup().id, accountName)}'
var sameRegion = toLower(replace(location, ' ', '')) == toLower(replace(secondaryLocation, ' ', ''))
var regions = [location, (sameRegion ? fail('The archive requires two distinct Azure regions.') : secondaryLocation)]
var digits = toLower(replace(producerObjectId, '-', ''))
var valid = map(split(producerObjectId, '-'), s => length(s)) == [8,4,4,4,12] && empty(filter(range(0, length(digits)), i => !contains('0123456789abcdef', substring(digits, i, 1))))
var producer = valid ? producerObjectId : fail('Supply the archive producer principal object ID as a GUID.')
var jobs = ['replica', 'purger']

resource account 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = { name: accountName }
resource db 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-11-15' existing = { parent: account, name: databaseName }
var parts = [
  { name: 'archive-hot', key: '/tenantId' }
  { name: 'archive-leases', key: '/id' }
  { name: 'archive-scan', key: '/id' }
]
resource containers 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-11-15' = [for part in parts: {
  parent: db
  name: part.name
  properties: { resource: { id: part.name, partitionKey: { kind: 'Hash', paths: [part.key], version: 2 } } }
}]
resource stores 'Microsoft.Storage/storageAccounts@2023-05-01' = [for (region, i) in regions: {
  name: '${prefix}${i == 0 ? 'p' : 's'}'
  location: region
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    minimumTlsVersion: 'TLS1_2'
  }
}]
resource tableServices 'Microsoft.Storage/storageAccounts/tableServices@2023-05-01' = [for (region, i) in regions: {
  parent: stores[i]
  name: 'default'
  properties: {}
}]
resource tables 'Microsoft.Storage/storageAccounts/tableServices/tables@2023-05-01' = [for (region, i) in regions: {
  parent: tableServices[i]
  name: 'Archive'
  properties: {}
}]
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${prefix}-plan'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: 'S1', tier: 'Standard', capacity: 1 }
  properties: { reserved: true }
}
resource workers 'Microsoft.Web/sites@2023-12-01' = [for job in jobs: {
  name: '${prefix}-${job}'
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
        { name: 'ARCHIVE_ROLE', value: job }
        { name: 'DATABASE', value: db.name }
        { name: 'COSMOS__accountEndpoint', value: account.properties.documentEndpoint }
        { name: 'AzureWebJobsStorage__accountName', value: stores[0].name }
        { name: 'PRIMARY_TABLE_ENDPOINT', value: stores[0].properties.primaryEndpoints.table }
        { name: 'SECONDARY_TABLE_ENDPOINT', value: stores[1].properties.primaryEndpoints.table }
        { name: 'AzureWebJobs.purger.Disabled', value: startPurge ? 'false' : 'true' }
        { name: 'FUNCTIONS_EXTENSION_VERSION', value: '~4' }
        { name: 'FUNCTIONS_WORKER_RUNTIME', value: 'python' }
        { name: 'ENABLE_ORYX_BUILD', value: 'true' }
        { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
      ]
    }
  }
}]

var host = 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
var writer = '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3'
var reader = '76199698-9eea-4c19-bc75-cec21354c6b6'
resource hosts 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (job, i) in jobs: {
  scope: stores[0]
  name: guid(stores[0].id, workers[i].id, host)
  properties: {
    principalId: workers[i].identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', host)
  }
}]
resource writers 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (region, i) in regions: {
  scope: tables[i]
  name: guid(tables[i].id, workers[0].id, writer)
  properties: {
    principalId: workers[0].identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', writer)
  }
}]
resource readers 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (region, i) in regions: {
  scope: tables[i]
  name: guid(tables[i].id, workers[1].id, reader)
  properties: {
    principalId: workers[1].identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', reader)
  }
}]
var grants = [
  { container: 0, principal: 'producer', role: '2' }
  { container: 0, principal: 'replica', role: '1' }
  { container: 1, principal: 'replica', role: '2' }
  { container: 0, principal: 'purger', role: '2' }
  { container: 2, principal: 'purger', role: '2' }
]
resource sqlRoles 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = [for grant in grants: {
  parent: account
  name: guid(account.id, containers[grant.container].id, grant.principal == 'producer' ? producer : workers[grant.principal == 'purger' ? 1 : 0].id, grant.role)
  properties: {
    scope: '${account.id}/dbs/${db.name}/colls/${containers[grant.container].name}'
    roleDefinitionId: '${account.id}/sqlRoleDefinitions/00000000-0000-0000-0000-00000000000${grant.role}'
    principalId: grant.principal == 'producer' ? producer : workers[grant.principal == 'purger' ? 1 : 0].identity.principalId
  }
}]

output functionNames object = { replica: workers[0].name, purger: workers[1].name }
