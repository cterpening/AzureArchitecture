// =============================================================================
// Azure Service Bus Messaging Patterns
// =============================================================================

@minLength(2)
@maxLength(12)
param projectName string
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'
param location string = resourceGroup().location
param resourceSuffix string = ''
param owner string = 'Integration-Team'
param costCenter string = 'Integration'
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30
@allowed(['Standard', 'Premium'])
param serviceBusSku string = 'Standard'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

type enterpriseOrderTarget = {
  apimName: string
  eventTopicName: string
  workflowName: string
  backendUrl: string
  backendAudience: string
}

@description('Existing API Management gateway and idempotent order fulfilment API for the optional message workflow.')
param enterpriseOrders enterpriseOrderTarget?

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)
var sbName = 'sb-${projectName}-${environment}-${shortSuffix}'
var kvName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logName = 'log-${projectName}-${environment}-${shortSuffix}'
var idName = 'id-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: idName
  location: location
  tags: commonTags
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: kvName
  location: location
  tags: commonTags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: tenant().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.
module sbNamespaceAvm 'br/public:avm/res/service-bus/namespace:0.17.2' = {
  name: 'avm-${uniqueString(deployment().name, sbName, 'sbNamespace')}'
  params: {
    name: sbName
    location: location
    tags: commonTags
    skuObject: { name: serviceBusSku }
    disableLocalAuth: false
    authorizationRules: []
    requireInfrastructureEncryption: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource sbNamespace 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' existing = {
  name: sbName
}

resource ordersQueue 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  parent: sbNamespace
  name: 'orders'
  properties: {
    maxSizeInMegabytes: 1024
    defaultMessageTimeToLive: 'P14D'
    deadLetteringOnMessageExpiration: true
  }
  dependsOn: [
    sbNamespaceAvm
  ]
}

resource notificationsQueue 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  parent: sbNamespace
  name: 'notifications'
  properties: {
    maxSizeInMegabytes: 1024
    defaultMessageTimeToLive: 'P7D'
    deadLetteringOnMessageExpiration: true
  }
  dependsOn: [
    sbNamespaceAvm
  ]
}

resource eventsTopic 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  parent: sbNamespace
  name: 'events'
  properties: {
    maxSizeInMegabytes: 1024
  }
  dependsOn: [
    sbNamespaceAvm
  ]
}

resource consumerASub 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  parent: eventsTopic
  name: 'consumer-a'
  properties: {
    maxDeliveryCount: 10
  }
}

resource consumerBSub 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  parent: eventsTopic
  name: 'consumer-b'
  properties: {
    maxDeliveryCount: 10
  }
}

resource sbDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-sb-${projectName}-${environment}'
  scope: sbNamespace
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'OperationalLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    sbNamespaceAvm
  ]
}

module orderFlow '../enterprise-orders/deployment.json' = if (enterpriseOrders != null) {
  name: 'enterprise-orders'
  params: {
    config: enterpriseOrders!
    location: location
    tags: commonTags
    namespaceName: sbName
    workflow: loadJsonContent('../enterprise-orders/workflow.json')
    apiDocument: loadJsonContent('../enterprise-orders/api.json')
    policy: loadTextContent('../enterprise-orders/gateway.xml')
  }
  dependsOn: [ordersQueue, notificationsQueue]
}

output serviceBusEndpoint string = sbNamespace.properties.serviceBusEndpoint
output identityClientId string = identity.properties.clientId
