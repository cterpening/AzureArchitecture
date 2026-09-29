@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'depenv'

@description('Owner tag')
param owner string = 'platform-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-DEV-001'

var resourceGroupName = 'rg-${workload}-${environment}'
var devCenterName = 'dc-${workload}-${environment}'
var projectName = 'proj-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource devCenter 'Microsoft.DevCenter/devcenters@2023-04-01' = {
  name: devCenterName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
}

resource devCenterProject 'Microsoft.DevCenter/projects@2023-04-01' = {
  name: projectName
  location: location
  tags: tags
  properties: {
    devCenterId: devCenter.id
    description: 'Deployment Environments project for ${workload}'
    maxDevBoxesPerUser: 3
  }
}

output devCenterId string = devCenter.id
output devCenterName string = devCenter.name
output projectId string = devCenterProject.id
output devCenterPrincipalId string = devCenter.identity.principalId
