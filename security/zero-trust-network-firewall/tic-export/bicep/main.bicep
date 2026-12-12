param firewallName string
param namespaceName string
param diagnosticsRuleName string
param location string = resourceGroup().location
param environment string
param owner string
param costCenter string
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'tic-firewall-witness'
  location: location
  tags: {
    Environment: environment
    Workload: 'tic-firewall-pilot'
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Restricted'
  }
}

resource firewall 'Microsoft.Network/azureFirewalls@2024-05-01' existing = { name: firewallName }
resource destination 'Microsoft.EventHub/namespaces@2024-01-01' existing = { name: namespaceName }
resource credentials 'Microsoft.EventHub/namespaces/authorizationRules@2024-01-01' existing = {
  parent: destination
  name: diagnosticsRuleName
}
resource hub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: destination
  name: 'tic-firewall-pilot'
  properties: {
    partitionCount: 2
    retentionDescription: {
      cleanupPolicy: 'Delete'
      retentionTimeInHours: 48
    }
  }
}
resource witness 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2024-01-01' = {
  parent: hub
  name: 'agency-witness'
}
resource receiver 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: hub
  name: guid(hub.id, identity.id, 'Azure Event Hubs Data Receiver')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a638d3c7-ab3a-418d-83e6-5f17a39d4fde')
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}
resource export 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: firewall
  name: 'tic-firewall-export'
  properties: {
    eventHubAuthorizationRuleId: credentials.id
    eventHubName: hub.name
    logs: [{category: 'AzureFirewallNetworkRule', enabled: true}]
  }
}
output hubName string = hub.name
output consumerGroup string = witness.name
output receiverClientId string = identity.properties.clientId
