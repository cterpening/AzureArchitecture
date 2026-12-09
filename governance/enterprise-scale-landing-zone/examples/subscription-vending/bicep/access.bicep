param appGroupId string

var contributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'b24988ac-6180-42a0-ab88-20f7382dd24c')

resource access 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, appGroupId, contributor)
  properties: {
    principalType: 'Group'
    principalId: appGroupId
    roleDefinitionId: contributor
  }
}
