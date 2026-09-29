@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'platform-team@example.com'
@description('Cost center')
param costCenter string = 'CC-PLT-001'

var tags = {
  Environment: environment
  Workload: 'aks-fleet'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource fleetManager 'Microsoft.ContainerService/fleets@2023-10-15' = {
  name: 'fleet-${environment}'
  location: location
  tags: tags
  properties: {}
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-fleet-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

output fleetId string = fleetManager.id
