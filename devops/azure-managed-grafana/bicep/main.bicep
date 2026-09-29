@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ops-team@example.com'
@description('Cost center')
param costCenter string = 'CC-OPS-003'

var tags = {
  Environment: environment
  Workload: 'managed-grafana'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource grafana 'Microsoft.Dashboard/grafana@2023-09-01' = {
  name: 'grafana-${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  identity: { type: 'SystemAssigned' }
  properties: {
    publicNetworkAccess: 'Enabled'
    apiKey: 'Enabled'
    deterministicOutboundIP: 'Enabled'
    grafanaMajorVersion: '10'
  }
}

resource monitorWorkspace 'Microsoft.Monitor/accounts@2023-04-03' = {
  name: 'amw-grafana-${environment}'
  location: location
  tags: tags
}

output grafanaEndpoint string = grafana.properties.endpoint
