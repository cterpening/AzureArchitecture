// Azure Service Bus Dead Letter Queue Pattern
// Pattern #145 — integration/service-bus-dlq

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'sbdlq'

@description('Owner tag.')
param owner string = 'integration-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Max delivery count before DLQ.')
param maxDeliveryCount int = 5

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var namespaceName = 'sbns-${workload}-${environment}'
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.
module sbNamespaceAvm 'br/public:avm/res/service-bus/namespace:0.17.2' = {
  name: 'avm-${uniqueString(deployment().name, namespaceName, 'sbNamespace')}'
  params: {
    name: namespaceName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    skuObject: {
      name: 'Standard'
      tier: 'Standard'
    }
    disableLocalAuth: false
    authorizationRules: []
    requireInfrastructureEncryption: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource sbNamespace 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' existing = {
  name: namespaceName
}

resource ordersQueue 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  parent: sbNamespace
  name: 'orders'
  properties: {
    maxDeliveryCount: maxDeliveryCount
    deadLetteringOnMessageExpiration: true
    lockDuration: 'PT1M'
    defaultMessageTimeToLive: 'P14D'
  }
  dependsOn: [
    sbNamespaceAvm
  ]
}

resource dlqProcessorQueue 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  parent: sbNamespace
  name: 'dlq-processor'
  properties: {
    maxDeliveryCount: 3
    lockDuration: 'PT5M'
    defaultMessageTimeToLive: 'P7D'
  }
  dependsOn: [
    sbNamespaceAvm
  ]
}

output namespaceName string = sbNamespace.name
output ordersQueueName string = ordersQueue.name
