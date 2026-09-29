@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ops-team@example.com'
@description('Cost center')
param costCenter string = 'CC-OPS-002'

var tags = {
  Environment: environment
  Workload: 'azure-dashboard'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-dash-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

resource dashboard 'Microsoft.Portal/dashboards@2020-09-01-preview' = {
  name: 'dash-ops-${environment}'
  location: location
  tags: tags
  properties: {
    lenses: []
    metadata: {}
  }
}

output dashboardId string = dashboard.id
