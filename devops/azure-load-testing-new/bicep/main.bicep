@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'qa-team@example.com'
@description('Cost center')
param costCenter string = 'CC-QA-001'

type eventHubConfig = {
  subscriptionId: string
  resourceGroup: string
  namespace: string
  name: string
}

@description('Optional existing Event Hubs entity for managed-identity device telemetry.')
param eventHubTarget eventHubConfig?

var tags = {
  Environment: environment
  Workload: 'load-testing'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource loadTest 'Microsoft.LoadTestService/loadTests@2022-12-01' = {
  name: 'alt-${environment}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {}
}

output loadTestId string = loadTest.id

module eventHubSender 'event-hub-sender.bicep' = if (eventHubTarget != null) {
  name: 'sender-${uniqueString(loadTest.id)}'
  scope: resourceGroup(eventHubTarget!.subscriptionId, eventHubTarget!.resourceGroup)
  params: {
    namespaceName: eventHubTarget!.namespace
    eventHubName: eventHubTarget!.name
    principalId: loadTest.identity.principalId
  }
}

output eventHubEnvironment object? = eventHubTarget == null ? null : {
  EVENTHUB_NAMESPACE: eventHubTarget!.namespace
  EVENTHUB_NAME: eventHubTarget!.name
}
