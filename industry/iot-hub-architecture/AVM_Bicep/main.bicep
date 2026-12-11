// ---------------------------------------------------------------------------
// IoT Solution with IoT Hub — Bicep mirror
// Reference: https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/iot
// ---------------------------------------------------------------------------

targetScope = 'subscription'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------

@description('Project identifier used in all resource names')
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string

@description('Azure region for all resources')
param location string = 'eastus2'

@description('IoT Hub SKU')
@allowed(['F1', 'B1', 'B2', 'B3', 'S1', 'S2', 'S3'])
param iotHubSku string = 'S1'

@description('IoT Hub capacity units')
param iotHubCapacity int = 1

@description('Optional private upload configuration. Stage endpoints with activate false before switching the upload target.')
param privateUpload object = {}

@description('Event Hubs SKU')
@allowed(['Basic', 'Standard', 'Premium'])
param eventHubSku string = 'Standard'

@description('Event Hubs capacity (throughput units)')
param eventHubCapacity int = 1

@description('Event Hub message retention in days')
param eventHubRetentionDays int = 1

@description('Cosmos DB consistency level')
@allowed(['Eventual', 'Session', 'BoundedStaleness', 'Strong', 'ConsistentPrefix'])
param cosmosConsistencyLevel string = 'Session'

@description('Cosmos DB throughput per container (RU/s)')
param cosmosThroughput int = 400

@description('Stream Analytics streaming units')
param streamAnalyticsUnits int = 1

@description('Functions App Service Plan SKU')
@allowed(['Y1', 'EP1', 'EP2', 'EP3'])
param functionsSku string = 'Y1'

@description('Log Analytics retention in days')
param logRetentionDays int = 30

@description('Extra tags to merge with CAF defaults')
param tags object = {}

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(subscription().subscriptionId, projectName, environment)
var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: 'Platform-Team'
    CostCenter: 'Engineering'
    DataClassification: 'Internal'
  },
  tags
)

// ---------------------------------------------------------------------------
// Resource Group
// ---------------------------------------------------------------------------

resource rg 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: 'rg-${projectName}-${environment}-${suffix}'
  location: location
  tags: commonTags
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------

module logAnalytics '../bicep/modules/log-analytics.bicep' = {
  name: 'logAnalytics'
  scope: rg
  params: {
    name: 'log-${projectName}-${environment}-${suffix}'
    location: location
    retentionDays: logRetentionDays
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// IoT Hub + DPS
// ---------------------------------------------------------------------------

module iotHub 'modules/iot-hub.bicep' = {
  name: 'iotHub'
  scope: rg
  params: {
    enableAvmTelemetry: enableAvmTelemetry

    name: 'iot-${projectName}-${environment}-${suffix}'
    dpsName: 'provs-${projectName}-${environment}-${suffix}'
    location: location
    sku: iotHubSku
    capacity: iotHubCapacity
    eventHubConnectionString: eventHubs.outputs.iotHubSendConnectionString
    storageConnectionString: storage.outputs.primaryBlobConnectionString
    uploadContainerName: storage.outputs.uploadContainerName
    privateUpload: privateUpload
    logAnalyticsWorkspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Event Hubs
// ---------------------------------------------------------------------------

module eventHubs '../bicep/modules/event-hubs.bicep' = {
  name: 'eventHubs'
  scope: rg
  params: {
    namespaceName: 'evhns-${projectName}-${environment}-${suffix}'
    location: location
    sku: eventHubSku
    capacity: eventHubCapacity
    retentionDays: eventHubRetentionDays
    logAnalyticsWorkspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Storage Account (cold path + file uploads)
// ---------------------------------------------------------------------------

module storage '../bicep/modules/storage.bicep' = {
  name: 'storage'
  scope: rg
  params: {
    name: 'st${projectName}${environment}${suffix}'
    location: location
    logAnalyticsWorkspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Cosmos DB (warm path)
// ---------------------------------------------------------------------------

module cosmosDb '../bicep/modules/cosmos-db.bicep' = {
  name: 'cosmosDb'
  scope: rg
  params: {
    accountName: 'cosmos-${projectName}-${environment}-${suffix}'
    location: location
    consistencyLevel: cosmosConsistencyLevel
    throughput: cosmosThroughput
    logAnalyticsWorkspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Stream Analytics
// ---------------------------------------------------------------------------

module streamAnalytics '../bicep/modules/stream-analytics.bicep' = {
  name: 'streamAnalytics'
  scope: rg
  params: {
    jobName: 'asa-${projectName}-${environment}-${suffix}'
    location: location
    streamingUnits: streamAnalyticsUnits
    eventHubNamespace: eventHubs.outputs.namespaceName
    telemetryEventHubName: eventHubs.outputs.telemetryHubName
    alertsEventHubName: eventHubs.outputs.alertsHubName
    streamAnalyticsListenKey: eventHubs.outputs.streamAnalyticsListenKey
    storageAccountName: storage.outputs.accountName
    storageAccountKey: storage.outputs.primaryAccessKey
    telemetryContainerName: storage.outputs.telemetryContainerName
    cosmosDbAccountKey: cosmosDb.outputs.primaryKey
    cosmosDbAccountId: cosmosDb.outputs.accountId
    cosmosDbDatabase: cosmosDb.outputs.databaseName
    cosmosDbStateContainer: cosmosDb.outputs.deviceStateContainerName
    logAnalyticsWorkspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Key Vault
// ---------------------------------------------------------------------------

module keyVault '../bicep/modules/key-vault.bicep' = {
  name: 'keyVault'
  scope: rg
  params: {
    name: 'kv-${projectName}-${environment}-${suffix}'
    location: location
    tenantId: tenant().tenantId
    logAnalyticsWorkspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Application Insights
// ---------------------------------------------------------------------------

module appInsights '../bicep/modules/app-insights.bicep' = {
  name: 'appInsights'
  scope: rg
  params: {
    name: 'appi-${projectName}-${environment}-${suffix}'
    location: location
    workspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Azure Functions
// ---------------------------------------------------------------------------

module functions '../bicep/modules/functions.bicep' = {
  name: 'functions'
  scope: rg
  params: {
    planName: 'asp-${projectName}-${environment}-${suffix}'
    appName: 'func-${projectName}-${environment}-${suffix}'
    location: location
    sku: functionsSku
    storageAccountName: storage.outputs.accountName
    storageAccountKey: storage.outputs.primaryAccessKey
    eventHubConnectionString: eventHubs.outputs.defaultConnectionString
    telemetryEventHubName: eventHubs.outputs.telemetryHubName
    functionsConsumerGroup: eventHubs.outputs.functionsConsumerGroupName
    alertsEventHubName: eventHubs.outputs.alertsHubName
    cosmosConnectionString: cosmosDb.outputs.primarySqlConnectionString
    cosmosDatabase: cosmosDb.outputs.databaseName
    cosmosEventsContainer: cosmosDb.outputs.deviceEventsContainerName
    iotHubConnectionString: 'HostName=${iotHub.outputs.hostname};SharedAccessKeyName=iothubowner;SharedAccessKey=${iotHub.outputs.primaryKey}'
    keyVaultUri: keyVault.outputs.vaultUri
    appInsightsConnectionString: appInsights.outputs.connectionString
    logAnalyticsWorkspaceId: logAnalytics.outputs.workspaceId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

module privateUploadNetwork '../private-upload/network.json' = if (!empty(privateUpload)) {
  name: 'private-device-uploads'
  scope: rg
  params: {
    location: location
    storageName: privateUpload.storageName
    hubId: resourceId(subscription().subscriptionId, rg.name, 'Microsoft.Devices/IotHubs', iotHub.outputs.name)
    hubPrincipalId: iotHub.outputs.principalId
    virtualNetworkId: privateUpload.virtualNetworkId
    endpointSubnetId: privateUpload.endpointSubnetId
    gatewaySubnetId: privateUpload.gatewaySubnetId
    gatewayHost: privateUpload.gatewayHost
    gatewayIdentityId: privateUpload.gatewayIdentityId
    certificateSecretId: privateUpload.certificateSecretId
    tags: commonTags
  }
}

output resourceGroupName string = rg.name
output iotHubName string = iotHub.outputs.name
output iotHubHostname string = iotHub.outputs.hostname
output dpsName string = iotHub.outputs.dpsName
output dpsIdScope string = iotHub.outputs.dpsIdScope
output eventHubNamespaceName string = eventHubs.outputs.namespaceName
output storageAccountName string = storage.outputs.accountName
output cosmosDbAccountName string = cosmosDb.outputs.accountName
output cosmosDbEndpoint string = cosmosDb.outputs.endpoint
output streamAnalyticsJobName string = streamAnalytics.outputs.jobName
output functionAppName string = functions.outputs.appName
output functionAppHostname string = functions.outputs.defaultHostname
output keyVaultName string = keyVault.outputs.name
output keyVaultUri string = keyVault.outputs.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.outputs.workspaceId
