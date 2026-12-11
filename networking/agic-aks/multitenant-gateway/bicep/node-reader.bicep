param principalId string
param identityResourceId string
var readerId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
resource nodeReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, identityResourceId, readerId)
  properties: { principalId: principalId, principalType: 'ServicePrincipal', roleDefinitionId: readerId }
}
