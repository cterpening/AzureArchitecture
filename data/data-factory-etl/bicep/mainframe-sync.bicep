param factoryName string
param vaultName string
param vaultUri string
param factoryPrincipalId string
param sqlHost string
param database string
param settings object

resource factory 'Microsoft.DataFactory/factories@2018-06-01' existing = { name: factoryName }
resource vault 'Microsoft.KeyVault/vaults@2023-02-01' existing = { name: vaultName }
resource password 'Microsoft.KeyVault/vaults/secrets@2023-02-01' existing = {
  parent: vault
  name: settings.passwordSecret
}
resource passwordReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(password.id, factoryPrincipalId, 'MfDb2Password')
  scope: password
  properties: {
    principalId: factoryPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
  }
}
resource runtime 'Microsoft.DataFactory/factories/integrationRuntimes@2018-06-01' = {
  parent: factory
  name: 'MainframeRuntime'
  properties: { type: 'SelfHosted' }
}
resource vaultLink 'Microsoft.DataFactory/factories/linkedservices@2018-06-01' = {
  parent: factory
  name: 'MainframeVault'
  properties: {
    type: 'AzureKeyVault'
    typeProperties: { baseUrl: vaultUri }
  }
}
var via = { type: 'IntegrationRuntimeReference', referenceName: runtime.name }
resource source 'Microsoft.DataFactory/factories/linkedservices@2018-06-01' = {
  parent: factory
  name: 'MainframeDb2'
  properties: {
    type: 'Db2'
    connectVia: via
    typeProperties: {
      connectionString: 'server=${settings.server};database=${settings.database};authenticationType=Basic;username=${settings.username};certificateCommonName=${settings.certificateCommonName};'
      password: {
        type: 'AzureKeyVaultSecret'
        store: { type: 'LinkedServiceReference', referenceName: vaultLink.name }
        secretName: settings.passwordSecret
      }
    }
  }
  dependsOn: [ runtime, vaultLink ]
}
resource target 'Microsoft.DataFactory/factories/linkedservices@2018-06-01' = {
  parent: factory
  name: 'MainframeSql'
  properties: {
    type: 'AzureSqlDatabase'
    connectVia: via
    typeProperties: {
      server: sqlHost
      database: database
      authenticationType: 'SystemAssignedManagedIdentity'
      encrypt: 'mandatory'
      trustServerCertificate: false
    }
  }
  dependsOn: [ runtime ]
}
resource journal 'Microsoft.DataFactory/factories/datasets@2018-06-01' = {
  parent: factory
  name: 'MainframeJournal'
  properties: {
    type: 'Db2Table'
    linkedServiceName: { type: 'LinkedServiceReference', referenceName: source.name }
    typeProperties: { schema: 'MF', table: 'CUSTOMER_CHANGES' }
  }
  dependsOn: [ source ]
}
resource stage 'Microsoft.DataFactory/factories/datasets@2018-06-01' = {
  parent: factory
  name: 'MainframeStage'
  properties: {
    type: 'AzureSqlTable'
    linkedServiceName: { type: 'LinkedServiceReference', referenceName: target.name }
    typeProperties: { schema: 'dbo', table: 'MfStage' }
  }
  dependsOn: [ target ]
}
resource sync 'Microsoft.DataFactory/factories/pipelines@2018-06-01' = {
  parent: factory
  name: 'SyncMainframeCustomers'
  properties: {
    concurrency: 1
    activities: loadJsonContent('../mainframe-sync/activities.json')
  }
  dependsOn: [ journal, stage ]
}
