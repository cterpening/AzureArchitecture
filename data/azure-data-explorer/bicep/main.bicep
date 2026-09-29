@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DAT-001'

var tags = {
  Environment: environment
  Workload: 'data-explorer'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource kustoCluster 'Microsoft.Kusto/clusters@2023-08-15' = {
  name: 'adx${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Dev(No SLA)_Standard_D11_v2'
    tier: 'Basic'
    capacity: 1
  }
  identity: { type: 'SystemAssigned' }
}

resource kustoDatabase 'Microsoft.Kusto/clusters/databases@2023-08-15' = {
  parent: kustoCluster
  name: 'telemetry-db'
  location: location
  kind: 'ReadWrite'
  properties: {
    hotCachePeriod: 'P7D'
    softDeletePeriod: 'P30D'
  }
}

output kustoUri string = kustoCluster.properties.uri
