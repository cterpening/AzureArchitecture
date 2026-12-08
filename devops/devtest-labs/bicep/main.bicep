@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'devtest-labs'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

var tags = { Environment: environment, Workload: workload, ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification }
var labName = 'dtl-${workload}-${environment}'

resource lab 'Microsoft.DevTestLab/labs@2018-09-15' = {
  name: labName
  location: location
  tags: tags
  properties: {}
}

resource vmCountPolicy 'Microsoft.DevTestLab/labs/policySets/policies@2018-09-15' = {
  name: '${labName}/default/UserOwnedLabVmCount'
  properties: {
    threshold: '5'
    evaluatorType: 'MaxValuePolicy'
    factName: 'UserOwnedLabVmCount'
    status: 'Enabled'
  }
  dependsOn: [
    lab
  ]
}
