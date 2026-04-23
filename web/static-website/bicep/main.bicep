// Static Website with Azure Static Web Apps
// This Bicep template deploys a static website using Azure Static Web Apps

@description('Prefix for all resource names')
param resourcePrefix string = 'staticweb'

@description('Azure region for resource group')
param location string = resourceGroup().location

@description('Azure region for Static Web App')
param swaLocation string = 'eastus2'

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Development'
  Project: 'StaticWebsite'
  ManagedBy: 'Bicep'
}

@description('SKU tier for Static Web App')
@allowed([
  'Free'
  'Standard'
])
param skuTier string = 'Free'

@description('SKU size for Static Web App')
@allowed([
  'Free'
  'Standard'
])
param skuSize string = 'Free'

@description('Custom domain name (leave empty to skip)')
param customDomain string = ''

@description('Enable Application Insights')
param enableApplicationInsights bool = false

@description('Log retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

// Variables
var uniqueSuffix = uniqueString(resourceGroup().id)
var swaName = '${resourcePrefix}-swa-${uniqueSuffix}'
var lawName = '${resourcePrefix}-law-${uniqueSuffix}'
var aiName = '${resourcePrefix}-ai-${uniqueSuffix}'

// Static Web App
resource staticWebApp 'Microsoft.Web/staticSites@2023-01-01' = {
  name: swaName
  location: swaLocation
  tags: tags
  sku: {
    name: skuTier
    tier: skuSize
  }
  properties: {
    buildProperties: {
      skipGithubActionWorkflowGeneration: true
    }
  }
}

// Custom Domain
resource customDomainResource 'Microsoft.Web/staticSites/customDomains@2023-01-01' = if (customDomain != '') {
  parent: staticWebApp
  name: customDomain
  properties: {}
}

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableApplicationInsights) {
  name: lawName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Application Insights
resource appInsights 'Microsoft.Insights/components@2020-02-02' = if (enableApplicationInsights) {
  name: aiName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// Outputs
output resourceGroupName string = resourceGroup().name
output staticWebAppName string = staticWebApp.name
output staticWebAppUrl string = 'https://${staticWebApp.properties.defaultHostname}'
output staticWebAppId string = staticWebApp.id
output apiKey string = staticWebApp.listSecrets().properties.apiKey
output applicationInsightsInstrumentationKey string = enableApplicationInsights ? appInsights.properties.InstrumentationKey : ''
output applicationInsightsConnectionString string = enableApplicationInsights ? appInsights.properties.ConnectionString : ''