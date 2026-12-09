@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'devtest-labs'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}
var labName = 'dtl-${workload}-${environment}'

resource lab 'Microsoft.DevTestLab/labs@2018-09-15' = {
  name: labName
  location: location
  tags: tags
  properties: {}
}

// Keep the native lab's storage, placement and identity defaults. The module enforces the per-user VM quota.
module vmCountPolicy 'br/public:avm/res/dev-test-lab/lab/policyset/policy:0.1.0' = {
  name: 'avm-vm-quota'
  params: {
    labName: lab.name
    name: 'UserOwnedLabVmCount'
    evaluatorType: 'MaxValuePolicy'
    factName: 'UserOwnedLabVmCount'
    status: 'Enabled'
    threshold: '5'
    enableTelemetry: enableAvmTelemetry
  }
  dependsOn: [
    lab
  ]
}
