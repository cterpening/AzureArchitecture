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
param owner string = 'Integration-Team'

@description('Cost center tag value')
param costCenter string = 'Integration'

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
var appInsightsName = 'appi-${projectName}-${environment}-${resourceSuffix}'
var sbName = 'sb-${projectName}-${environment}-${resourceSuffix}'
var storageAccountName = 'stlogic${projectName}${resourceSuffix}'
var aspName = 'asp-logic-${projectName}-${environment}-${resourceSuffix}'
var logicAppName = 'logic-${projectName}-${environment}-${resourceSuffix}'
var integrationAccountName = 'ia-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics + App Insights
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

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  kind: 'web'
  tags: commonTags
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// ---------------------------------------------------------------------------
// Service Bus Namespace + Topics + Subscription
// ---------------------------------------------------------------------------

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

resource topicOrders 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  name: 'orders'
  parent: serviceBus
  properties: {
    defaultMessageTimeToLive: 'P14D'
  }
}

resource topicNotifications 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  name: 'notifications'
  parent: serviceBus
  properties: {
    defaultMessageTimeToLive: 'P14D'
  }
}

resource subFulfillment 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  name: 'fulfillment'
  parent: topicOrders
  properties: {
    maxDeliveryCount: 10
  }
}

// ---------------------------------------------------------------------------
// Storage Account (for Logic Apps Standard)
// ---------------------------------------------------------------------------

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

// ---------------------------------------------------------------------------
// App Service Plan (Windows WS1 for Logic Apps Standard)
// ---------------------------------------------------------------------------

resource appServicePlan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: aspName
  location: location
  tags: commonTags
  kind: 'windows'
  sku: {
    name: 'WS1'
    tier: 'WorkflowStandard'
  }
  properties: {}
}

// ---------------------------------------------------------------------------
// Logic Apps Standard
// ---------------------------------------------------------------------------

// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module logicAppAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, logicAppName, 'logicApp')}'
  params: {
    serverFarmResourceId: appServicePlan.id
    kind: 'functionapp,workflowapp'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: logicAppName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    siteConfig: {
      appSettings: [
        {
          name: 'APP_KIND'
          value: 'workflowApp'
        }
        {
          name: 'AzureWebJobsStorage'
          value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=core.windows.net'
        }
        {
          name: 'WEBSITE_CONTENTAZUREFILECONNECTIONSTRING'
          value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=core.windows.net'
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'dotnet'
        }
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: appInsights.properties.InstrumentationKey
        }
      ]
    }
    httpsOnly: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource logicApp 'Microsoft.Web/sites@2022-09-01' existing = {
  name: logicAppName
}

// ---------------------------------------------------------------------------
// Integration Account (B2B, EDI, XML)
// ---------------------------------------------------------------------------

resource integrationAccount 'Microsoft.Logic/integrationAccounts@2019-05-01' = {
  name: integrationAccountName
  location: location
  tags: commonTags
  sku: {
    name: 'Basic'
  }
  properties: {}
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource sbDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-sb-${resourceSuffix}'
  scope: serviceBus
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
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output logicAppId string = logicApp.id
output logicAppName string = logicApp.name
output integrationAccountId string = integrationAccount.id
output serviceBusNamespaceName string = serviceBus.name
output logAnalyticsWorkspaceId string = logAnalytics.id
