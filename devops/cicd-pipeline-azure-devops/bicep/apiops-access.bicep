param serviceName string
param principalId string
@allowed(['extract', 'publish'])
param mode string

resource service 'Microsoft.ApiManagement/service@2024-05-01' existing = {
  name: serviceName
}

var readerId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
resource reader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(service.id, principalId, readerId)
  scope: service
  properties: {
    roleDefinitionId: readerId
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}

resource writerRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' = if (mode == 'publish') {
  name: guid(resourceGroup().id, serviceName, 'apiops-publisher')
  properties: {
    roleName: 'APIOps API publisher - ${serviceName}'
    description: 'Import API specifications and update API policies. Pair with Reader on the individual APIM service.'
    type: 'CustomRole'
    permissions: [
      {
        actions: [
          'Microsoft.ApiManagement/service/apis/write'
          'Microsoft.ApiManagement/service/apis/operations/write'
          'Microsoft.ApiManagement/service/apis/policies/write'
        ]
      }
    ]
    assignableScopes: [resourceGroup().id]
  }
}

resource writer 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (mode == 'publish') {
  scope: service
  name: guid(service.id, principalId, 'apiops-publisher')
  properties: {
    roleDefinitionId: writerRole.id
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}

resource lookupRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' = if (mode == 'publish') {
  name: guid(resourceGroup().id, serviceName, 'apiops-group-lookup')
  properties: {
    roleName: 'APIOps group lookup - ${serviceName}'
    type: 'CustomRole'
    permissions: [
      {
        actions: ['Microsoft.Resources/subscriptions/resourceGroups/read']
      }
    ]
    assignableScopes: [resourceGroup().id]
  }
}

resource groupLookup 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (mode == 'publish') {
  name: guid(resourceGroup().id, serviceName, principalId, 'apiops-group-lookup')
  properties: {
    roleDefinitionId: lookupRole.id
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}
