@minLength(1)
@maxLength(512)
param tagName string

@allowed(['audit', 'enforce'])
param mode string = 'audit'

var tagContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4a9ae827-6dc8-4573-8ac7-8239d42aa03f')

resource assignment 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 'caf-inherit-tag'
  location: resourceGroup().location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    displayName: 'Inherit a missing resource group tag'
    policyDefinitionId: tenantResourceId('Microsoft.Authorization/policyDefinitions', 'ea3f2387-9b95-492a-a190-fcdc54f7b070')
    enforcementMode: mode == 'enforce' ? 'Default' : 'DoNotEnforce'
    parameters: {
      tagName: { value: tagName }
    }
  }
}

resource grant 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (mode == 'enforce') {
  name: guid(resourceGroup().id, assignment.name, tagContributor)
  properties: {
    roleDefinitionId: tagContributor
    principalType: 'ServicePrincipal'
    principalId: assignment.identity.principalId
  }
}
