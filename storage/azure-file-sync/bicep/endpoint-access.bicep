param accountName string
param shareName string
param syncPrincipalId string

var accountContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '17d1049b-9a84-46fb-8f53-869881c3d3ab')
var fileContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '69566ab7-960f-475b-8e7c-b3118f30c6bd')

resource account 'Microsoft.Storage/storageAccounts@2023-01-01' existing = {
  name: accountName
}

resource fileService 'Microsoft.Storage/storageAccounts/fileServices@2023-01-01' existing = {
  parent: account
  name: 'default'
}

resource share 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-01-01' existing = {
  parent: fileService
  name: shareName
}

resource accountAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: account
  name: guid(account.id, syncPrincipalId, accountContributor)
  properties: {
    roleDefinitionId: accountContributor
    principalId: syncPrincipalId
    principalType: 'ServicePrincipal'
  }
}

resource shareAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: share
  name: guid(share.id, syncPrincipalId, fileContributor)
  properties: {
    roleDefinitionId: fileContributor
    principalId: syncPrincipalId
    principalType: 'ServicePrincipal'
  }
}
