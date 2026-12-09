targetScope = 'subscription'

param name string
param location string
param appGroupId string
param tags object

resource application 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: name
  location: location
  tags: tags
}

module access 'access.bicep' = {
  scope: application
  name: 'application-group-access'
  params: {
    appGroupId: appGroupId
  }
}

output resourceGroupId string = application.id
