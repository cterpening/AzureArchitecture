@description('Project name (max 14 chars, lowercase alphanumeric).')
@maxLength(14)
param projectName string

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

@description('Log Analytics retention in days.')
param logRetentionDays int = 30

@description('Resource owner.')
param owner string

@description('Cost center.')
param costCenter string

@description('Additional tags.')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = take(uniqueString(resourceGroup().id, projectName), 6)
var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Internal'
  },
  tags
)

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
module eventHubNamespaceAvm 'br/public:avm/res/event-hub/namespace:0.15.3' = {
  name: 'avm-${uniqueString(deployment().name, 'evhns-${projectName}-${resourceSuffix}', 'eventHubNamespace')}'
  params: {
    name: 'evhns-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    skuCapacity: 1
    skuName: 'Standard'
    disableLocalAuth: false
    authorizationRules: []
    publicNetworkAccess: 'Enabled'
    kafkaEnabled: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventHubNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' existing = {
  name: 'evhns-${projectName}-${resourceSuffix}'
}

resource eventHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  parent: eventHubNamespace
  name: 'events'
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
  dependsOn: [
    eventHubNamespaceAvm
  ]
}

resource avroSchemaGroup 'Microsoft.EventHub/namespaces/schemagroups@2022-10-01-preview' = {
  parent: eventHubNamespace
  name: 'event-schemas'
  properties: {
    schemaCompatibility: 'Forward'
    schemaType: 'Avro'
  }
  dependsOn: [
    eventHubNamespaceAvm
  ]
}

resource jsonSchemaGroup 'Microsoft.EventHub/namespaces/schemagroups@2022-10-01-preview' = {
  parent: eventHubNamespace
  name: 'json-schemas'
  properties: {
    schemaCompatibility: 'Backward'
    schemaType: 'Json'
  }
  dependsOn: [
    eventHubNamespaceAvm
  ]
}

resource consumerGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2022-10-01-preview' = {
  parent: eventHub
  name: 'processor-consumer'
  properties: {}
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-evhns'
  scope: eventHubNamespace
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'ArchiveLogs'
        enabled: true
      }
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
    eventHubNamespaceAvm
  ]
}

output resourceGroupName string = resourceGroup().name
output eventHubNamespaceName string = eventHubNamespace.name
output schemaGroupAvroName string = avroSchemaGroup.name
output schemaGroupJsonName string = jsonSchemaGroup.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
