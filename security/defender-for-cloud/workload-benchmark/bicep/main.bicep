targetScope = 'resourceGroup'

@description('Deny public storage networking and shared-key access in the pilot group.')
param enforceStorage bool = false

var enforced = enforceStorage ? ['network', 'identity'] : []
var controls = loadJsonContent('../controls.json')
resource assignments 'Microsoft.Authorization/policyAssignments@2024-05-01' = [for c in controls: {
  name: 'baseline-${c.key}'
  properties: {
    displayName: '${c.benchmark} - ${c.key}'
    policyDefinitionId: tenantResourceId('Microsoft.Authorization/policyDefinitions', c.definitionId)
    definitionVersion: c.version
    enforcementMode: contains(enforced, c.key) ? 'Default' : 'DoNotEnforce'
    parameters: contains(enforced, c.key) ? union(c.parameters, { effect: { value: 'Deny' } }) : c.parameters
  }
}]
output assignmentIds array = [for (c, i) in controls: assignments[i].id]
