// Event Hubs and Azure Functions - Performance and Scale
// Bicep implementation equivalent to the Terraform configuration

@description('Project name used for resource naming')
param projectName string = 'eventhub-func'

@description('Environment name (dev, staging, prod)')
param environment string = 'dev'

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Event Hubs namespace SKU')
@allowed(['Basic', 'Standard', 'Premium'])
param eventhubSku string = 'Standard'

@description('Event Hubs throughput units (1-20 for Standard, 1-10 for Premium)')
@minValue(1)
@maxValue(20)
param eventhubCapacity int = 2

@description('Number of partitions for the Event Hub (affects parallel processing)')
@minValue(2)
@maxValue(32)
param eventhubPartitionCount int = 4

@description('Message retention in days (1-7 for Standard, 1-90 for Premium)')
@minValue(1)
@maxValue(90)
param eventhubMessageRetention int = 1

@description('Enable auto-inflate for Event Hubs namespace')
param enableAutoInflate bool = false

@description('Maximum throughput units when auto-inflate is enabled')
@minValue(1)
@maxValue(20)
param maximumThroughputUnits int = 10

@description('Function App plan type')
@allowed(['Premium', 'Dedicated'])
param functionAppPlanType string = 'Premium'

@description('Function App SKU (EP1, EP2, EP3 for Premium, or an App Service SKU for Dedicated)')
param functionAppSku string = 'EP1'

@description('Function App runtime stack')
@allowed(['dotnet-isolated', 'dotnet', 'node', 'python', 'java'])
param functionAppRuntime string = 'dotnet-isolated'

@description('Function App runtime version')
param functionAppRuntimeVersion string = '10.0'

@description('Number of workers for Premium plan')
@minValue(1)
@maxValue(20)
param functionAppWorkerCount int = 1

@description('Maximum number of workers for elastic scale')
@minValue(1)
@maxValue(30)
param maximumElasticWorkerCount int = 10

@description('Storage account tier')
@allowed(['Standard', 'Premium'])
param storageAccountTier string = 'Standard'

@description('Storage account replication type')
@allowed(['LRS', 'GRS', 'RAGRS', 'ZRS', 'GZRS', 'RAGZRS'])
param storageAccountReplicationType string = 'ZRS'

@description('Enable Application Insights for monitoring')
param enableApplicationInsights bool = true

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logAnalyticsRetentionDays int = 30

@description('Enable system-assigned managed identity')
param enableManagedIdentity bool = true

@description('Tags to apply to all resources')
param tags object = {
  ManagedBy: 'Bicep'
  Purpose: 'EventProcessing'
}

// Generate unique suffix for resource names
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var workerRuntime = functionAppRuntime == 'dotnet' ? 'dotnet-isolated' : functionAppRuntime

var uniqueSuffix = uniqueString(resourceGroup().id)
var resourceSuffix = toLower(substring(uniqueSuffix, 0, 6))

// Resource names
var eventhubNamespaceName = 'evhns-${projectName}-${environment}-${resourceSuffix}'
var eventhubName = 'evh-events-${environment}'
var storageAccountName = 'st${replace(projectName, '-', '')}${environment}${resourceSuffix}'
var functionAppName = 'func-${projectName}-${environment}-${resourceSuffix}'
var appServicePlanName = 'asp-${projectName}-${environment}-${resourceSuffix}'
var appInsightsName = 'appi-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'

// Merge tags
var commonTags = union(tags, {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
})

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableApplicationInsights) {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logAnalyticsRetentionDays
  }
}

// Application Insights
resource appInsights 'Microsoft.Insights/components@2020-02-02' = if (enableApplicationInsights) {
  name: appInsightsName
  location: location
  tags: commonTags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: enableApplicationInsights ? logAnalytics.id : null
  }
}

// Event Hubs Namespace
// For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
module eventhubNamespaceAvm 'br/public:avm/res/event-hub/namespace:0.15.3' = {
  name: 'avm-${uniqueString(deployment().name, eventhubNamespaceName, 'eventhubNamespace')}'
  params: {
    name: eventhubNamespaceName
    location: location
    tags: commonTags
    skuCapacity: eventhubCapacity
    skuName: eventhubSku
    disableLocalAuth: false
    authorizationRules: []
    publicNetworkAccess: 'Enabled'
    kafkaEnabled: eventhubSku != 'Basic'
    isAutoInflateEnabled: enableAutoInflate
    maximumThroughputUnits: enableAutoInflate ? maximumThroughputUnits : null
    zoneRedundant: eventhubSku == 'Premium'
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventhubNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' existing = {
  name: eventhubNamespaceName
}

// Event Hub
resource eventhub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  parent: eventhubNamespace
  name: eventhubName
  properties: {
    partitionCount: eventhubPartitionCount
    messageRetentionInDays: eventhubMessageRetention
  }
  dependsOn: [
    eventhubNamespaceAvm
  ]
}

// Event Hub Authorization Rule for Function App
resource eventhubAuthRule 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2022-10-01-preview' = {
  parent: eventhub
  name: 'function-listen-rule'
  properties: {
    rights: ['Listen']
  }
}

// Storage Account for Function App
resource storageAccount 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: '${storageAccountTier}_${storageAccountReplicationType}'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

// Storage Container for checkpoints
resource checkpointsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${storageAccount.name}/default/eventhub-checkpoints'
  properties: {
    publicAccess: 'None'
  }
}

// App Service Plan (for Premium or Dedicated plans)
resource appServicePlan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: appServicePlanName
  location: location
  tags: commonTags
  sku: {
    name: functionAppSku
    capacity: functionAppWorkerCount
  }
  kind: 'linux'
  properties: {
    reserved: true
    maximumElasticWorkerCount: functionAppPlanType == 'Premium' ? maximumElasticWorkerCount : null
  }
}

// Linux Function App
resource functionApp 'Microsoft.Web/sites@2022-09-01' = {
  name: functionAppName
  location: location
  tags: commonTags
  kind: 'functionapp,linux'
  identity: enableManagedIdentity
    ? {
        type: 'SystemAssigned'
      }
    : null
  properties: {
    serverFarmId: appServicePlan.id
    siteConfig: {
      linuxFxVersion: workerRuntime == 'dotnet-isolated'
        ? 'DOTNET-ISOLATED|${functionAppRuntimeVersion}'
        : functionAppRuntime == 'node'
            ? 'NODE|${functionAppRuntimeVersion}'
            : functionAppRuntime == 'python'
                ? 'PYTHON|${functionAppRuntimeVersion}'
                : 'JAVA|${functionAppRuntimeVersion}'
      alwaysOn: true
      use32BitWorkerProcess: false
      ftpsState: 'FtpsOnly'
      http20Enabled: true
      appSettings: [
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: workerRuntime
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'WEBSITE_RUN_FROM_PACKAGE'
          value: '1'
        }
        {
          name: 'AzureWebJobsStorage'
          value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=${az.environment().suffixes.storage}'
        }
        {
          name: 'WEBSITE_CONTENTAZUREFILECONNECTIONSTRING'
          value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=${az.environment().suffixes.storage}'
        }
        {
          name: 'WEBSITE_CONTENTSHARE'
          value: toLower(functionAppName)
        }
        {
          name: 'EventHubConnection'
          value: eventhubAuthRule.listKeys().primaryConnectionString
        }
        {
          name: 'EventHubName'
          value: eventhubName
        }
        {
          name: 'StorageConnection'
          value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=${az.environment().suffixes.storage}'
        }
        {
          name: 'EVENTHUB_PARTITION_COUNT'
          value: string(eventhubPartitionCount)
        }
        {
          name: 'EVENTHUB_MAX_BATCH_SIZE'
          value: '100'
        }
        {
          name: 'EVENTHUB_PREFETCH_COUNT'
          value: '300'
        }
        {
          name: 'EVENTHUB_BATCH_CHECKPOINT_FREQUENCY'
          value: '1'
        }
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: enableApplicationInsights ? appInsights!.properties.InstrumentationKey : ''
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: enableApplicationInsights ? appInsights!.properties.ConnectionString : ''
        }
      ]
      cors: {
        allowedOrigins: [
          'https://portal.azure.com'
        ]
      }
    }
    httpsOnly: true
  }
}

// Diagnostic Settings for Event Hubs
resource eventhubDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableApplicationInsights) {
  name: 'eventhub-diagnostics'
  scope: eventhubNamespace
  properties: {
    workspaceId: enableApplicationInsights ? logAnalytics.id : null
    logs: [
      {
        category: 'ArchiveLogs'
        enabled: true
      }
      {
        category: 'OperationalLogs'
        enabled: true
      }
      {
        category: 'AutoScaleLogs'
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
    eventhubNamespaceAvm
  ]
}

// Diagnostic Settings for Function App
resource functionDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableApplicationInsights) {
  name: 'function-diagnostics'
  scope: functionApp
  properties: {
    workspaceId: enableApplicationInsights ? logAnalytics.id : null
    logs: [
      {
        category: 'FunctionAppLogs'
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

// Outputs
output resourceGroupName string = resourceGroup().name
output resourceGroupLocation string = resourceGroup().location

output eventhubNamespaceName string = eventhubNamespace.name
output eventhubNamespaceId string = eventhubNamespace.id
output eventhubName string = eventhub.name
@secure()
output eventhubConnectionString string = eventhubAuthRule.listKeys().primaryConnectionString
output eventhubPartitionCount int = eventhub.properties.partitionCount

output functionAppName string = functionApp.name
output functionAppId string = functionApp.id
output functionAppDefaultHostname string = functionApp.properties.defaultHostName
output functionAppPrincipalId string = enableManagedIdentity ? functionApp.identity.principalId : ''
output functionAppOutboundIpAddresses string = functionApp.properties.outboundIpAddresses

output storageAccountName string = storageAccount.name
output storageAccountId string = storageAccount.id
@secure()
output storageAccountPrimaryConnectionString string = 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=${az.environment().suffixes.storage}'

output applicationInsightsName string = enableApplicationInsights ? appInsights.name : ''
@secure()
output applicationInsightsInstrumentationKey string = enableApplicationInsights
  ? appInsights!.properties.InstrumentationKey
  : ''
@secure()
output applicationInsightsConnectionString string = enableApplicationInsights
  ? appInsights!.properties.ConnectionString
  : ''
output applicationInsightsAppId string = enableApplicationInsights ? appInsights!.properties.AppId : ''

output logAnalyticsWorkspaceName string = enableApplicationInsights ? logAnalytics.name : ''
output logAnalyticsWorkspaceId string = enableApplicationInsights ? logAnalytics.id : ''

output servicePlanName string = appServicePlan.name
output servicePlanId string = appServicePlan.id

output deploymentInstructions string = '''
To deploy your function code:

1. Using Azure CLI:
   az functionapp deployment source config-zip \
     --resource-group ${resourceGroup().name} \
     --name ${functionApp.name} \
     --src <path-to-your-zip-file>

2. Using VS Code:
   - Install Azure Functions extension
   - Right-click on the function app
   - Select "Deploy to Function App"

3. Using GitHub Actions:
   - Set up deployment credentials
   - Use the publish profile from the portal

Event Hub Connection String is available in the outputs (use --output json to view secure values)
'''

output monitoringUrls object = {
  functionAppUrl: 'https://${functionApp.properties.defaultHostName}'
  azurePortalUrl: 'https://portal.azure.com/#@/resource${functionApp.id}'
  appInsightsUrl: enableApplicationInsights ? 'https://portal.azure.com/#@/resource${appInsights.id}' : ''
}
