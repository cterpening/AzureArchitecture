@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'integration-team@example.com'
@description('Cost center')
param costCenter string = 'CC-INT-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'logic-apps-consumption'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module logicAppAvm 'br/public:avm/res/logic/workflow:0.6.0' = {
  name: 'avm-${uniqueString(deployment().name, 'la-consumption-${environment}', 'logicApp')}'
  params: {
    workflowTriggers: {}
    workflowActions: {}
    name: 'la-consumption-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    state: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource logicApp 'Microsoft.Logic/workflows@2019-05-01' existing = {
  name: 'la-consumption-${environment}'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-la-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

output logicAppId string = logicApp.id
