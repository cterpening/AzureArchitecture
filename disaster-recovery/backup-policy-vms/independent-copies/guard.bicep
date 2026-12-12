@description('Deploy in the security subscription, in the same region as its associated vault.')
param location string
param name string
@description('The vault provisioning identity receives read access to this guard.')
param vaultDeployerObjectId string
param tags object

resource guard 'Microsoft.DataProtection/resourceGuards@2024-04-01' = {
  name: name
  location: location
  tags: tags
  properties: { vaultCriticalOperationExclusionList: [] }
}
var readerRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
resource readGuard 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: guard
  name: guid(guard.id, vaultDeployerObjectId, readerRole)
  properties: {
    roleDefinitionId: readerRole
    principalId: vaultDeployerObjectId
  }
}
output guardId string = guard.id
