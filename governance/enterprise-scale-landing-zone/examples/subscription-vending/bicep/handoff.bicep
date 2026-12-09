targetScope = 'managementGroup'

param name string
param subscriptionId string
param location string
param appGroupId string
param tags object

module application 'application.bicep' = {
  scope: subscription(subscriptionId)
  name: '${name}-handoff'
  params: {
    name: name
    location: location
    appGroupId: appGroupId
    tags: tags
  }
}

output resourceGroupId string = application.outputs.resourceGroupId
