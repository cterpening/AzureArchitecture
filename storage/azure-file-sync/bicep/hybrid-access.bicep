param accountName string
param shareName string
param groups object

resource account 'Microsoft.Storage/storageAccounts@2023-01-01' existing = { name: accountName }
resource fileService 'Microsoft.Storage/storageAccounts/fileServices@2023-01-01' existing = {
  parent: account
  name: 'default'
}
resource share 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-01-01' existing = {
  parent: fileService
  name: shareName
}

var roleIds = {
  readers: 'aba4ae5f-2193-4029-9191-0cb91df5e314'
  contributors: '0c867c2a-1d8c-454a-a3db-ab2ea1bdc8bb'
  aclAdmins: 'bbf004e3-0e4b-4f86-ae4f-1f8fb47b357b'
}

resource smbGroups 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for pair in items(roleIds): {
  scope: share
  name: guid(share.id, toLower(groups[pair.key]), pair.value)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', pair.value)
    principalId: groups[pair.key]
    principalType: 'Group'
  }
}]
