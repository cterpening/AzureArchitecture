@description('Existing account in the deployment resource group.')
param storageAccountName string
param shareName string
param readerGroupId string
resource account 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageAccountName }
resource service 'Microsoft.Storage/storageAccounts/fileServices@2023-05-01' existing = { parent: account, name: 'default' }
resource media 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01' existing = { parent: service, name: shareName }
var role = subscriptionResourceId('Microsoft.Authorization/roleDefinitions','aba4ae5f-2193-4029-9191-0cb91df5e314')
resource reader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(media.id, readerGroupId, role)
  scope: media
  properties: { principalId: readerGroupId, principalType: 'Group', roleDefinitionId: role }
}
output mediaShareId string = media.id
