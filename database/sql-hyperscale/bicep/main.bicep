@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'sql-hyperscale'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@secure()
param adminPassword string

var tags = { Environment: environment, Workload: workload, ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification }
var sqlServerName = 'sql-${workload}-${environment}'

resource sqlServer 'Microsoft.Sql/servers@2023-02-01-preview' = {
  name: sqlServerName
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    administratorLogin: 'sqladmin'
    administratorLoginPassword: adminPassword
    version: '12.0'
  }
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
}
