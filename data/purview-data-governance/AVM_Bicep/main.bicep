@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var storageName = 'st${projectName}${resourceSuffix}'
var evhnsName = 'evhns-${projectName}-${resourceSuffix}'
var purviewName = 'pview-${projectName}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

// For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
module evhNamespaceAvm 'br/public:avm/res/event-hub/namespace:0.15.3' = {
  name: 'avm-${uniqueString(deployment().name, evhnsName, 'evhNamespace')}'
  params: {
    name: evhnsName
    location: location
    tags: commonTags
    skuCapacity: 1
    skuName: 'Standard'
    disableLocalAuth: false
    authorizationRules: []
    publicNetworkAccess: 'Enabled'
    kafkaEnabled: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource evhNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' existing = {
  name: evhnsName
}

resource purviewNotificationsHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: 'purview-notifications'
  parent: evhNamespace
  properties: {
    partitionCount: 2
    messageRetentionInDays: 1
  }
  dependsOn: [
    evhNamespaceAvm
  ]
}

resource purviewAccount 'Microsoft.Purview/accounts@2021-07-01' = {
  name: purviewName
  location: location
  tags: commonTags
  identity: { type: 'SystemAssigned' }
  properties: {
    managedResourceGroupName: 'mrg-${purviewName}'
  }
}

var storageBlobDataReaderRole = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
)

resource purviewStorageRbac 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, purviewAccount.id, storageBlobDataReaderRole)
  scope: storageAccount
  properties: {
    roleDefinitionId: storageBlobDataReaderRole
    principalId: purviewAccount.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource purviewDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-purview-${resourceSuffix}'
  scope: purviewAccount
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ScanStatusLogEvent'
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
}

output purviewAccountName string = purviewAccount.name
output purviewCatalogEndpoint string = purviewAccount.properties.endpoints.catalog
output purviewScanEndpoint string = purviewAccount.properties.endpoints.scan
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalytics.id
