@description('Project name (max 14 chars, lowercase alphanumeric)')
@maxLength(14)
param projectName string

@description('Deployment environment')
param environment string

@description('Azure region')
param location string

@description('Log Analytics retention in days')
param logRetentionDays int = 30

@description('Workload owner')
param owner string

@description('Cost center')
param costCenter string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = substring(uniqueString(resourceGroup().id, projectName), 0, 6)

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.
module serviceBusNamespaceAvm 'br/public:avm/res/service-bus/namespace:0.17.2' = {
  name: 'avm-${uniqueString(deployment().name, 'sb-${projectName}-${resourceSuffix}', 'serviceBusNamespace')}'
  params: {
    name: 'sb-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    skuObject: {
      name: 'Premium'
      tier: 'Premium'
      capacity: 1
    }
    disableLocalAuth: true
    authorizationRules: []
    requireInfrastructureEncryption: false
    premiumMessagingPartitions: 1
    minimumTlsVersion: '1.2'
    enableTelemetry: enableAvmTelemetry
  }
}

resource serviceBusNamespace 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' existing = {
  name: 'sb-${projectName}-${resourceSuffix}'
}

resource ordersQueue 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  parent: serviceBusNamespace
  name: 'orders'
  properties: {
    requiresSession: true
    deadLetteringOnMessageExpiration: true
    defaultMessageTimeToLive: 'P7D'
    maxSizeInMegabytes: 1024
    enablePartitioning: false
    lockDuration: 'PT5M'
  }
  dependsOn: [
    serviceBusNamespaceAvm
  ]
}

resource notificationsQueue 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  parent: serviceBusNamespace
  name: 'notifications'
  properties: {
    requiresSession: false
    deadLetteringOnMessageExpiration: true
    defaultMessageTimeToLive: 'P1D'
    maxSizeInMegabytes: 1024
  }
  dependsOn: [
    serviceBusNamespaceAvm
  ]
}

resource eventsTopic 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  parent: serviceBusNamespace
  name: 'events'
  properties: {
    defaultMessageTimeToLive: 'P7D'
    maxSizeInMegabytes: 1024
  }
  dependsOn: [
    serviceBusNamespaceAvm
  ]
}

resource analyticsSubscription 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  parent: eventsTopic
  name: 'analytics-sub'
  properties: {
    maxDeliveryCount: 10
    deadLetteringOnMessageExpiration: true
    defaultMessageTimeToLive: 'P1D'
  }
}

resource diagnosticSetting 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-sb-${resourceSuffix}'
  scope: serviceBusNamespace
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'OperationalLogs'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'VNetAndIPFilteringLogs'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'RuntimeAuditLogs'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
  }
  dependsOn: [
    serviceBusNamespaceAvm
  ]
}

output resourceGroupName string = resourceGroup().name
output serviceBusNamespaceName string = serviceBusNamespace.name
output serviceBusNamespaceEndpoint string = serviceBusNamespace.properties.serviceBusEndpoint
output ordersQueueName string = ordersQueue.name
output eventsTopicName string = eventsTopic.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
