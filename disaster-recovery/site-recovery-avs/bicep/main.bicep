@description('Primary Azure region (source AVS)')
param primaryLocation string = 'eastus'

@description('Secondary Azure region (DR target)')
param secondaryLocation string = 'westus2'

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'asr-avs'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var rsvName = 'rsv-${workload}-${environment}'
var policyName = 'asr-policy-vmware-${environment}'

resource recoveryVault 'Microsoft.RecoveryServices/vaults@2023-06-01' = {
  name: rsvName
  location: secondaryLocation
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publicNetworkAccess: 'Enabled'
  }
}

resource replicationPolicy 'Microsoft.RecoveryServices/vaults/replicationPolicies@2023-06-01' = {
  parent: recoveryVault
  name: policyName
  properties: {
    providerSpecificInput: {
      instanceType: 'InMageRcm'
      appConsistentFrequencyInMinutes: 60
      crashConsistentFrequencyInMinutes: 5
      enableMultiVmSync: 'true'
      recoveryPointHistoryInMinutes: 1440
    }
  }
}
