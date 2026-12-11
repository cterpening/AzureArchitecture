param location string
param tags object
param prefix string
param brokerName string
param issuer string
resource broker 'Microsoft.ServiceBus/namespaces@2024-01-01' = {
  name: brokerName
  location: location
  tags: tags
  sku: { name: 'Premium', tier: 'Premium', capacity: 1 }
  properties: { disableLocalAuth: true, premiumMessagingPartitions: 1 }
}
resource transfers 'Microsoft.ServiceBus/namespaces/queues@2024-01-01' = {
  parent: broker
  name: 'transfers'
  properties: { lockDuration: 'PT1M', maxDeliveryCount: 8, deadLetteringOnMessageExpiration: true }
}
resource worker 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${prefix}-transfers'
  location: location
  tags: tags
}
resource federation 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  name: 'transfer-workers'
  parent: worker
  properties: { issuer: issuer, audiences: ['api://AzureADTokenExchange'], subject: 'system:serviceaccount:batch:transfer-worker' }
}
var receiver = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0')
resource receiveGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(transfers.id,worker.id,receiver)
  scope: transfers
  properties: { roleDefinitionId: receiver, principalId: worker.properties.principalId, principalType: 'ServicePrincipal' }
}
output clientId string = worker.properties.clientId
output principalId string = worker.properties.principalId
