@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed([
  'dev'
  'staging'
  'prod'
])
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

@description('Additional custom tags')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var appInsightsName = 'appi-${projectName}-${resourceSuffix}'
var signalRName = 'sigr-${projectName}-${resourceSuffix}'
var appServicePlanName = 'asp-${projectName}-${resourceSuffix}'
var webAppName = 'app-${projectName}-${resourceSuffix}'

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
  tags: commonTags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

resource signalR 'Microsoft.SignalRService/signalR@2023-02-01' = {
  name: signalRName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_S1'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    features: [
      {
        flag: 'ServiceMode'
        value: 'Default'
      }
      {
        flag: 'EnableConnectivityLog'
        value: 'True'
      }
      {
        flag: 'EnableMessagingLog'
        value: 'True'
      }
    ]
    cors: {
      allowedOrigins: [
        '*'
      ]
    }
  }
}

resource appServicePlan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: appServicePlanName
  location: location
  tags: commonTags
  sku: {
    name: 'B1'
    tier: 'Basic'
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module webAppAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, webAppName, 'webApp')}'
  params: {
    serverFarmResourceId: appServicePlan.id
    kind: 'app'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: webAppName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'NODE|24-lts'
      appSettings: [
        {
          name: 'Azure__SignalR__ConnectionString'
          value: signalR.listKeys().primaryConnectionString
        }
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: appInsights.properties.InstrumentationKey
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsights.properties.ConnectionString
        }
      ]
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource webApp 'Microsoft.Web/sites@2022-09-01' existing = {
  name: webAppName
}

resource signalRDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-sigr-${resourceSuffix}'
  scope: signalR
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        categoryGroup: 'allLogs'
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

output resourceGroupName string = resourceGroup().name
output signalrEndpoint string = 'https://${signalR.properties.hostName}'
output webAppUrl string = 'https://${webApp.properties.defaultHostName}'
output logAnalyticsWorkspaceId string = logAnalytics.id
