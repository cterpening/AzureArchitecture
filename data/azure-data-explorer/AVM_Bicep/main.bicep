@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DAT-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'data-explorer'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// When unspecified, the cluster uses IPv4, engine V3 and auto-stop when inactive. Optimized autoscale and purge are disabled.
module kustoClusterAvm 'br/public:avm/res/kusto/cluster:0.11.1' = {
  name: 'avm-${uniqueString(deployment().name, 'adx${environment}', 'kustoCluster')}'
  params: {
    publicIPType: 'IPv4'
    availabilityZones: []
    name: 'adx${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    capacity: 1
    sku: 'Dev(No SLA)_Standard_D11_v2'
    tier: 'Basic'
    enableTelemetry: enableAvmTelemetry
  }
}

resource kustoCluster 'Microsoft.Kusto/clusters@2023-08-15' existing = {
  name: 'adx${environment}'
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
  dependsOn: [
    kustoClusterAvm
  ]
}

output kustoUri string = kustoCluster.properties.uri
