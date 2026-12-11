param namespaceName string
param producerId string
param location string
param tags object

resource bus 'Microsoft.ServiceBus/namespaces@2024-01-01' = {
  name: namespaceName
  location: location
  tags: tags
  sku: { name: 'Standard', tier: 'Standard' }
  properties: { minimumTlsVersion: '1.2', disableLocalAuth: false }
}
resource retail 'Microsoft.ServiceBus/namespaces/topics@2024-01-01' = {
  parent: bus
  name: 'retail-events'
  properties: { requiresDuplicateDetection: false }
}
resource subscription 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2024-01-01' = {
  parent: retail
  name: 'fabric-inventory'
  properties: { lockDuration: 'PT1M', maxDeliveryCount: 10, deadLetteringOnMessageExpiration: true }
}
resource listen 'Microsoft.ServiceBus/namespaces/AuthorizationRules@2024-01-01' = {
  parent: bus
  name: 'fabric-listen'
  properties: { rights: ['Listen'] }
}
var senderRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '69a216fc-b8fb-44d8-bc22-1f3c2cd27a39')
resource sender 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(retail.id, producerId, senderRole)
  scope: retail
  properties: { roleDefinitionId: senderRole, principalId: producerId, principalType: 'ServicePrincipal' }
}
