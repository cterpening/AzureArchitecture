@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ops-team@example.com'
@description('Cost center')
param costCenter string = 'CC-OPS-002'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

module dashboardAvm 'br/public:avm/res/portal/dashboard:0.3.2' = {
  name: 'avm-${uniqueString(deployment().name, 'dash-ops-${environment}', 'dashboard')}'
  params: {
    name: 'dash-ops-${environment}'
    location: location
    tags: tags
    lenses: []
    metadata: {}
    enableTelemetry: enableAvmTelemetry
  }
}

resource dashboard 'Microsoft.Portal/dashboards@2020-09-01-preview' existing = {
  name: 'dash-ops-${environment}'
}

output dashboardId string = dashboard.id
