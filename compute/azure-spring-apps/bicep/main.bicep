@description('Project name used in resource naming')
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

@description('Azure Spring Apps SKU')
@allowed(['Basic', 'Standard', 'Enterprise'])
param springSku string = 'Standard'

@description('Owner tag value')
param owner string = 'App-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

var springName = 'spring-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var appInsightsName = 'appi-${projectName}-${environment}-${resourceSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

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
  kind: 'java'
  tags: commonTags
  properties: {
    Application_Type: 'java'
    WorkspaceResourceId: logAnalytics.id
    IngestionMode: 'LogAnalytics'
  }
}

resource springService 'Microsoft.AppPlatform/Spring@2023-05-01-preview' = {
  name: springName
  location: location
  tags: commonTags
  sku: {
    name: springSku
    tier: springSku
  }
  properties: {}
}

resource springApp 'Microsoft.AppPlatform/Spring/apps@2023-05-01-preview' = {
  name: 'demo-app'
  parent: springService
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    public: true
    httpsOnly: false
  }
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${springName}'
  scope: springService
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ApplicationConsole'
        enabled: true
      }
      {
        category: 'SystemLogs'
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

output springServiceId string = springService.id
output springServiceName string = springService.name
output demoAppName string = springApp.name
output appInsightsConnectionString string = appInsights.properties.ConnectionString
output logAnalyticsWorkspaceId string = logAnalytics.id
