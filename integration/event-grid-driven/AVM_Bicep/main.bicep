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
var evgtOrdersName = 'evgt-orders-${projectName}-${resourceSuffix}'
var evgdName = 'evgd-${projectName}-${environment}-${resourceSuffix}'
var sbName = 'sb-${projectName}-${environment}-${resourceSuffix}'
var storageAccountName = 'stfunc${projectName}${resourceSuffix}'
var funcPlanName = 'asp-func-${projectName}-${resourceSuffix}'
var funcAppName = 'func-${projectName}-${environment}-${resourceSuffix}'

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

// Event Grid Custom Topic
// The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.
module evgtOrdersAvm 'br/public:avm/res/event-grid/topic:0.10.0' = {
  name: 'avm-${uniqueString(deployment().name, evgtOrdersName, 'evgtOrders')}'
  params: {
    name: evgtOrdersName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    disableLocalAuth: false
    minimumTlsVersionAllowed: '1.2'
    inputSchema: 'CloudEventSchemaV1_0'
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource evgtOrders 'Microsoft.EventGrid/topics@2022-06-15' existing = {
  name: evgtOrdersName
}

// Event Grid Domain
resource evgDomain 'Microsoft.EventGrid/domains@2022-06-15' = {
  name: evgdName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    inputSchema: 'CloudEventSchemaV1_0'
    publicNetworkAccess: 'Enabled'
  }
}

resource evgDomainTopicInventory 'Microsoft.EventGrid/domains/topics@2022-06-15' = {
  name: 'inventory'
  parent: evgDomain
}

// Service Bus
resource serviceBus 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' = {
  name: sbName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Standard'
  }
  identity: {
    type: 'SystemAssigned'
  }
}

resource queueInventory 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  name: 'inventory-updates'
  parent: serviceBus
  properties: {
    maxDeliveryCount: 10
  }
}

// Function App
resource storageAccount 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource funcPlan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: funcPlanName
  location: location
  tags: commonTags
  kind: 'linux'
  sku: {
    name: 'Y1'
    tier: 'Dynamic'
  }
  properties: {
    reserved: true
  }
}

resource funcApp 'Microsoft.Web/sites@2022-09-01' = {
  name: funcAppName
  location: location
  tags: commonTags
  kind: 'functionapp,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: funcPlan.id
    siteConfig: {
      linuxFxVersion: 'NODE|22'
      appSettings: [
        {
          name: 'AzureWebJobsStorage'
          value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=core.windows.net'
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'node'
        }
      ]
    }
    httpsOnly: true
  }
}

// Diagnostic settings
resource evgdDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-evgd-${resourceSuffix}'
  scope: evgDomain
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'DeliveryFailures'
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

output eventGridTopicEndpoint string = evgtOrders.properties.endpoint
output eventGridDomainEndpoint string = evgDomain.properties.endpoint
output serviceBusNamespaceName string = serviceBus.name
output functionAppName string = funcApp.name
output logAnalyticsWorkspaceId string = logAnalytics.id
