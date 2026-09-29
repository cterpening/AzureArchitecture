@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'qa-team@example.com'
@description('Cost center')
param costCenter string = 'CC-QA-001'

var tags = {
  Environment: environment
  Workload: 'load-testing'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource loadTest 'Microsoft.LoadTestService/loadTests@2022-12-01' = {
  name: 'alt-${environment}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {}
}

output loadTestId string = loadTest.id
