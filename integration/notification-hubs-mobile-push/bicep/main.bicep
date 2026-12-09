@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Notification Hubs namespace SKU')
@allowed(['Free', 'Standard'])
param skuName string = 'Standard'

@description('Log retention in days')
param logRetentionDays int = 30

@description('Existing same-region storage account for namespace operational logs. Omit to skip this archive.')
param namespaceLogStorageAccountId string = ''

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var nhNamespaceName = 'nhns-${projectName}-${environment}-${resourceSuffix}'
var nhName = 'nh-${projectName}-${environment}'
var sbNamespaceName = 'sb-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// ---------------------------------------------------------------------------
// Notification Hub Namespace
// ---------------------------------------------------------------------------

resource nhNamespace 'Microsoft.NotificationHubs/namespaces@2023-09-01' = {
  name: nhNamespaceName
  location: location
  tags: commonTags
  sku: {
    name: skuName
  }
  properties: {
    namespaceType: 'NotificationHub'
  }
}

// ---------------------------------------------------------------------------
// Notification Hub
// ---------------------------------------------------------------------------

resource notificationHub 'Microsoft.NotificationHubs/namespaces/notificationHubs@2023-09-01' = {
  name: nhName
  parent: nhNamespace
  location: location
  tags: commonTags
  properties: {}
}

// ---------------------------------------------------------------------------
// Service Bus Namespace + push-results queue
// ---------------------------------------------------------------------------

resource serviceBus 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' = {
  name: sbNamespaceName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Standard'
  }
}

resource pushResultsQueue 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  name: 'push-results'
  parent: serviceBus
  properties: {
    maxDeliveryCount: 5
    deadLetteringOnMessageExpiration: true
    defaultMessageTimeToLive: 'P7D'
  }
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource nhnsDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(namespaceLogStorageAccountId)) {
  name: 'diag-nhns-${resourceSuffix}'
  scope: nhNamespace
  properties: {
    storageAccountId: namespaceLogStorageAccountId
    logs: [
      {
        category: 'OperationalLogs'
        enabled: true
      }
    ]
  }
}

resource hubMetrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-hub-metrics-${resourceSuffix}'
  scope: notificationHub
  properties: {
    workspaceId: logAnalytics.id
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output notificationHubNamespaceName string = nhNamespace.name
output notificationHubName string = notificationHub.name
output serviceBusNamespaceName string = serviceBus.name
output logAnalyticsWorkspaceId string = logAnalytics.id
