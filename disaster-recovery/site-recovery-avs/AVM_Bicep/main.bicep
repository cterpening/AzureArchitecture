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

var rsvName = 'rsv-${workload}-${environment}'
var policyName = 'asr-policy-vmware-${environment}'

module recoveryVaultAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, rsvName, 'recoveryVault')}'
  params: {
    name: rsvName
    location: secondaryLocation
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource recoveryVault 'Microsoft.RecoveryServices/vaults@2023-06-01' existing = {
  name: rsvName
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
  dependsOn: [
    recoveryVaultAvm
  ]
}
