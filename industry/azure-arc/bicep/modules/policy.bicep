targetScope = 'resourceGroup'

param namePrefix string
param location string

// Built-in: "Configure Azure Arc-enabled machines" initiative
var arcGovernanceInitiativeId = '/providers/Microsoft.Authorization/policySetDefinitions/53448c70-089b-4f52-8f38-89196d7f2de1'

resource arcGovernanceAssignment 'Microsoft.Authorization/policyAssignments@2022-06-01' = {
  name: 'arc-gov-${namePrefix}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    displayName: 'Arc Governance — ${namePrefix}'
    description: 'Enforces baseline security and monitoring on all Azure Arc-enabled machines.'
    policyDefinitionId: arcGovernanceInitiativeId
    enforcementMode: 'Default'
  }
}

// Custom audit policy: Arc servers must have monitoring agent
resource requireMmaPolicy 'Microsoft.Authorization/policyDefinitions@2021-06-01' = {
  name: 'require-mma-arc-${namePrefix}'
  properties: {
    displayName: 'Arc servers must have the monitoring agent installed'
    description: 'Audits Azure Arc-enabled servers missing the Microsoft Monitoring Agent extension.'
    policyType: 'Custom'
    mode: 'All'
    metadata: {
      category: 'Azure Arc'
      version: '1.0.0'
    }
    policyRule: {
      if: {
        allOf: [
          {
            field: 'type'
            equals: 'Microsoft.HybridCompute/machines'
          }
          {
            field: 'Microsoft.HybridCompute/machines/extensions[*].type'
            notIn: [
              'MicrosoftMonitoringAgent'
              'OmsAgentForLinux'
            ]
          }
        ]
      }
      then: {
        effect: 'Audit'
      }
    }
  }
}

resource requireMmaAssignment 'Microsoft.Authorization/policyAssignments@2022-06-01' = {
  name: 'require-mma-${namePrefix}'
  properties: {
    displayName: 'Arc servers must have monitoring agent'
    policyDefinitionId: requireMmaPolicy.id
    enforcementMode: 'Default'
  }
}

output arcGovernanceAssignmentId string = arcGovernanceAssignment.id
output arcGovernancePrincipalId string = arcGovernanceAssignment.identity.principalId
