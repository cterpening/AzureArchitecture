// Azure Policy Exemptions
// Pattern #148 — governance/policy-exemptions
// Subscription-scoped deployment to assign policy at RG level

targetScope = 'subscription'

@description('Workload tag.')
param workload string = 'govexempt'

@description('Environment tag.')
param environment string = 'dev'

@description('Owner tag.')
param owner string = 'governance-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Exemption expiry date (ISO 8601).')
param exemptionExpiryDate string = '2026-12-31T00:00:00Z'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var rgName = 'rg-${workload}-${environment}'

// Policy assignment at subscription scope (audit all VMs without disk encryption)
module policyAssignmentAvm 'br/public:avm/res/authorization/policy-assignment/sub-scope:0.1.0' = {
  name: 'avm-${uniqueString(deployment().name, 'audit-vm-disk-enc-${environment}', 'policyAssignment')}'
  params: {
    managedIdentities: {}
    name: 'audit-vm-disk-enc-${environment}'
    displayName: 'Audit VMs without disk encryption'
    policyDefinitionId: '/providers/Microsoft.Authorization/policyDefinitions/0961003e-5a0a-4549-abde-af6a37f2724d'
    description: 'Audit policy requiring disk encryption on all VMs.'
    enableTelemetry: enableAvmTelemetry
  }
}

resource policyAssignment 'Microsoft.Authorization/policyAssignments@2022-06-01' existing = {
  name: 'audit-vm-disk-enc-${environment}'
}

// Waiver exemption scoped to the workload resource group
resource exemption 'Microsoft.Authorization/policyExemptions@2022-07-01-preview' = {
  name: 'exempt-dev-vm-disk-enc'
  properties: {
    displayName: 'Dev environment waiver — ${workload}'
    description: 'Temporary waiver. Expires ${exemptionExpiryDate}.'
    policyAssignmentId: policyAssignment.id
    exemptionCategory: 'Waiver'
    expiresOn: exemptionExpiryDate
  }
  dependsOn: [
    policyAssignmentAvm
  ]
}

// Note: in production, use targetScope = 'resourceGroup' in a sub-module and pass the RG scope

output policyAssignmentId string = policyAssignment.id
output exemptionId string = exemption.id
