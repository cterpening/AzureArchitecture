@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Db2 source fields, Key Vault password secret name and Entra SQL administrator for the optional customer journal pipeline.')
param mainframeSync object = {}

resource syncSqlAdmin 'Microsoft.Sql/servers/administrators@2021-11-01' = if (!empty(mainframeSync)) {
  parent: sqlServer
  name: 'ActiveDirectory'
  properties: {
    administratorType: 'ActiveDirectory'
    login: mainframeSync.sqlAdminLogin
    sid: mainframeSync.sqlAdminObjectId
    tenantId: tenant().tenantId
  }
}

module customerSync '../bicep/mainframe-sync.bicep' = if (!empty(mainframeSync)) {
  name: 'mainframe-sync-${uniqueString(adfName)}'
  params: {
    factoryName: dataFactory.name
    factoryPrincipalId: dataFactory.identity.principalId
    vaultName: keyVault.name
    vaultUri: keyVault.properties.vaultUri
    sqlHost: sqlServer.properties.fullyQualifiedDomainName
    database: sqlDatabase.name
    settings: mainframeSync
  }
  dependsOn: [ dataFactoryAvm, sqlDatabase, keyVault ]
}

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('SQL admin login')
param sqlAdminLogin string = 'sqladminuser'

@description('SQL admin password')
@secure()
param sqlAdminPassword string

@description('SQL database SKU')
param sqlSku string = 'S1'

@description('Owner tag value')
param owner string = 'Data-Team'

@description('Cost center tag value')
param costCenter string = 'DataEngineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

type regionalTarget = {
  recoveryFactoryName: string
  recoveryLocation: string
  recoveryResourceGroup: string
  sqlListener: string
  database: string
  primaryRuntime: string
  recoveryRuntime: string
}

@description('Second-region factory and read-write Azure SQL failover-group listener for finance replay.')
param regionalReplay regionalTarget?

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var rawStorageName = 'straw${projectName}${resourceSuffix}'
var curatedStorageName = 'stcurated${projectName}${resourceSuffix}'
var sqlServerName = 'sql-${projectName}-${environment}-${resourceSuffix}'
var sqlDbName = 'sqldb-${projectName}-${environment}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var adfName = 'adf-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// ---------------------------------------------------------------------------
// Storage Accounts (ADLS Gen2)
// ---------------------------------------------------------------------------

resource rawStorage 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: rawStorageName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    isHnsEnabled: true
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource curatedStorage 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: curatedStorageName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    isHnsEnabled: true
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource landingContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${rawStorageName}/default/landing'
  dependsOn: [rawStorage]
  properties: {
    publicAccess: 'None'
  }
}

resource curatedContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${curatedStorageName}/default/curated'
  dependsOn: [curatedStorage]
  properties: {
    publicAccess: 'None'
  }
}

// ---------------------------------------------------------------------------
// Azure SQL Server + Database
// ---------------------------------------------------------------------------

resource sqlServer 'Microsoft.Sql/servers@2022-05-01-preview' = {
  name: sqlServerName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    administratorLogin: sqlAdminLogin
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
  }
}

resource sqlDatabase 'Microsoft.Sql/servers/databases@2022-05-01-preview' = {
  name: sqlDbName
  parent: sqlServer
  location: location
  tags: commonTags
  sku: {
    name: sqlSku
    tier: 'Standard'
  }
}

resource sqlFirewall 'Microsoft.Sql/servers/firewallRules@2022-05-01-preview' = {
  name: 'AllowAzureServices'
  parent: sqlServer
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// ---------------------------------------------------------------------------
// Key Vault
// ---------------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// Azure Data Factory
// ---------------------------------------------------------------------------

module dataFactoryAvm 'br/public:avm/res/data-factory/factory:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, adfName, 'dataFactory')}'
  params: {
    name: adfName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    globalParameters: {
      environment: {
        type: 'String'
        value: environment
      }
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource dataFactory 'Microsoft.DataFactory/factories@2018-06-01' existing = {
  name: adfName
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource adfDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-adf-${resourceSuffix}'
  scope: dataFactory
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ActivityRuns'
        enabled: true
      }
      {
        category: 'PipelineRuns'
        enabled: true
      }
      {
        category: 'TriggerRuns'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    dataFactoryAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

module recoveryFactory './recovery-factory.bicep' = if (regionalReplay != null) {
  name: 'finance-recovery-factory'
  scope: resourceGroup(regionalReplay!.recoveryResourceGroup)
  params: {
    name: regionalReplay!.recoveryFactoryName
    location: regionalReplay!.recoveryLocation
    primaryRegion: location
    primaryFactory: adfName
    tags: commonTags
    enableAvmTelemetry: enableAvmTelemetry
  }
}

module primaryReplay '../replay/factory.json' = if (regionalReplay != null) {
  name: 'finance-primary-pipeline'
  params: {
    factoryName: dataFactory.name
    sqlListener: regionalReplay!.sqlListener
    database: regionalReplay!.database
    integrationRuntime: regionalReplay!.primaryRuntime
  }
  dependsOn: [dataFactoryAvm]
}

module recoveryReplay '../replay/factory.json' = if (regionalReplay != null) {
  name: 'finance-recovery-pipeline'
  scope: resourceGroup(regionalReplay!.recoveryResourceGroup)
  params: {
    factoryName: recoveryFactory!.outputs.factoryName
    sqlListener: regionalReplay!.sqlListener
    database: regionalReplay!.database
    integrationRuntime: regionalReplay!.recoveryRuntime
  }
}

output dataFactoryId string = dataFactory.id
output dataFactoryName string = dataFactory.name
output rawStorageAccountName string = rawStorage.name
output curatedStorageAccountName string = curatedStorage.name
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
