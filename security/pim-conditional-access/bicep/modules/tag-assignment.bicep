targetScope = 'resourceGroup'

param assignmentName string
param policyDefinitionId string

resource assignment 'Microsoft.Authorization/policyAssignments@2022-06-01' = {
  name: assignmentName
  properties: {
    policyDefinitionId: policyDefinitionId
    description: 'Deny resources without Environment tag'
    displayName: 'Require Environment tag'
  }
}
