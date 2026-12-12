param namespaceName string
@allowed(['qlik-pilot','precisely-pilot'])
param hubName string
param senderObjectId string
param receiverObjectId string
resource ns 'Microsoft.EventHub/namespaces@2024-01-01' existing = { name: namespaceName }
resource hub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: ns
  name: hubName
  properties: { partitionCount: 1, retentionDescription: { cleanupPolicy: 'Delete', retentionTimeInHours: 168 } }
}
var senderRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions','2b629674-e913-4c01-ae53-ef4638d8f975')
var receiverRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions','a638d3c7-ab3a-418d-83e6-5f17a39d4fde')
resource send 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hub.id, senderObjectId, senderRole)
  scope: hub
  properties: { principalId: senderObjectId, roleDefinitionId: senderRole }
}
resource receive 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hub.id, receiverObjectId, receiverRole)
  scope: hub
  properties: { principalId: receiverObjectId, roleDefinitionId: receiverRole }
}
output topic string = hub.name
