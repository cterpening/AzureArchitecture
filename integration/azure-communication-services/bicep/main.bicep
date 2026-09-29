@description('Location')
param location string = 'eastus'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'comms-team@example.com'
@description('Cost center')
param costCenter string = 'CC-COMMS-001'

var tags = {
  Environment: environment
  Workload: 'acs'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource communicationService 'Microsoft.Communication/communicationServices@2023-03-31' = {
  name: 'acs-${environment}'
  location: 'global'
  tags: tags
  properties: {
    dataLocation: 'United States'
  }
}

output communicationServiceId string = communicationService.id
