// Azure Dev Box
// Pattern #164 — devops/azure-dev-box

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'devbox'

@description('Owner tag.')
param owner string = 'platform-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var devCenterName = 'dc-${workload}-${environment}'
var projectName = 'proj-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

module devCenterAvm 'br/public:avm/res/dev-center/devcenter:0.2.1' = {
  name: 'avm-${uniqueString(deployment().name, devCenterName, 'devCenter')}'
  params: {
    name: devCenterName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource devCenter 'Microsoft.DevCenter/devcenters@2023-04-01' existing = {
  name: devCenterName
}

resource project 'Microsoft.DevCenter/projects@2023-04-01' = {
  name: projectName
  location: location
  tags: tags
  properties: {
    devCenterId: devCenter.id
  }
  dependsOn: [
    devCenterAvm
  ]
}

output devCenterId string = devCenter.id
output projectId string = project.id
