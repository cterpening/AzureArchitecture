// Azure SQL Ledger
// Pattern #153 — database/sql-ledger

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'sqlledger'

@description('Owner tag.')
param owner string = 'data-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Confidential'

@description('SQL admin login.')
param sqlAdminLogin string = 'sqladmin'

@secure()
@description('SQL admin password.')
param sqlAdminPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var serverName = 'sql-${workload}-${environment}'
var dbName = 'sqldb-${workload}-${environment}'
var workspaceName = 'log-${workload}-${environment}'
var storageName = toLower(take(replace('stledger${workload}${environment}', '-', ''), 24))

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  sku: {
    name: 'Standard_GRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

// The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.
module sqlServerAvm 'br/public:avm/res/sql/server:0.23.2' = {
  name: 'avm-${uniqueString(deployment().name, serverName, 'sqlServer')}'
  params: {
    auditSettings: {}
    name: serverName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    administratorLogin: sqlAdminLogin
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
    enableTelemetry: enableAvmTelemetry
  }
}

resource sqlServer 'Microsoft.Sql/servers@2022-11-01-preview' existing = {
  name: serverName
}

resource sqlDb 'Microsoft.Sql/servers/databases@2022-11-01-preview' = {
  parent: sqlServer
  name: dbName
  location: location
  tags: tags
  sku: {
    name: 'GP_Gen5'
    tier: 'GeneralPurpose'
    capacity: 2
    family: 'Gen5'
  }
  properties: {
    isLedgerOn: true
    collation: 'SQL_Latin1_General_CP1_CI_AS'
  }
  dependsOn: [
    sqlServerAvm
  ]
}

output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output databaseName string = sqlDb.name
