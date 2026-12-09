@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ops-team@example.com'
@description('Cost center')
param costCenter string = 'CC-OPS-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'monitor-logs'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// The workspace preserves resource-context access, local authentication, and uncapped ingestion when the original template leaves these settings unspecified.
module logWorkspaceAvm 'br/public:avm/res/operational-insights/workspace:0.16.2' = {
  name: 'avm-${uniqueString(deployment().name, 'log-central-${environment}', 'logWorkspace')}'
  params: {
    dataRetention: 90
    forceCmkForQuery: false
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
      disableLocalAuth: false
    }
    skuName: 'PerGB2018'
    name: 'log-central-${environment}'
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' existing = {
  name: 'log-central-${environment}'
}

resource containerInsights 'Microsoft.OperationsManagement/solutions@2015-11-01-preview' = {
  name: 'ContainerInsights(${logWorkspace.name})'
  location: location
  tags: tags
  plan: {
    name: 'ContainerInsights(${logWorkspace.name})'
    publisher: 'Microsoft'
    product: 'OMSGallery/ContainerInsights'
    promotionCode: ''
  }
  properties: {
    workspaceResourceId: logWorkspace.id
  }
  dependsOn: [
    logWorkspaceAvm
  ]
}

output workspaceId string = logWorkspace.id
