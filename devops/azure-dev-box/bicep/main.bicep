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

resource devCenter 'Microsoft.DevCenter/devcenters@2023-04-01' = {
  name: devCenterName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
}

resource project 'Microsoft.DevCenter/projects@2023-04-01' = {
  name: projectName
  location: location
  tags: tags
  properties: {
    devCenterId: devCenter.id
  }
}

output devCenterId string = devCenter.id
output projectId string = project.id
