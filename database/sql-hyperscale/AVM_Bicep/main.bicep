@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'sql-hyperscale'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@secure()
param adminPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}
var sqlServerName = 'sql-${workload}-${environment}'

// The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.
module sqlServerAvm 'br/public:avm/res/sql/server:0.23.2' = {
  name: 'avm-${uniqueString(deployment().name, sqlServerName, 'sqlServer')}'
  params: {
    auditSettings: {}
    name: sqlServerName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    administratorLogin: 'sqladmin'
    administratorLoginPassword: adminPassword
    enableTelemetry: enableAvmTelemetry
  }
}

resource sqlServer 'Microsoft.Sql/servers@2023-02-01-preview' existing = {
  name: sqlServerName
}

resource hyperscaleDb 'Microsoft.Sql/servers/databases@2023-02-01-preview' = {
  parent: sqlServer
  name: 'db-hyperscale-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'HS_Gen5'
    tier: 'Hyperscale'
    capacity: 2
    family: 'Gen5'
  }
  dependsOn: [
    sqlServerAvm
  ]
}
