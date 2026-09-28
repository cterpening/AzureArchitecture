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

@description('APIM publisher name')
param apimPublisherName string = 'Platform Team'

@description('APIM publisher email')
param apimPublisherEmail string = 'platform@example.com'

@description('APIM SKU name')
@allowed(['Developer', 'Basic', 'BasicV2', 'Standard', 'StandardV2', 'Premium'])
param apimSkuName string = 'Developer'

@description('Log retention in days')
param logRetentionDays int = 30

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
var apimName = 'apim-${projectName}-${resourceSuffix}'
var apicName = 'apic-${projectName}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource apim 'Microsoft.ApiManagement/service@2022-08-01' = {
  name: apimName
  location: location
  tags: commonTags
  sku: {
    name: apimSkuName
    capacity: 1
  }
  identity: { type: 'SystemAssigned' }
  properties: {
    publisherName: apimPublisherName
    publisherEmail: apimPublisherEmail
  }
}

resource apiCenter 'Microsoft.ApiCenter/services@2024-03-01' = {
  name: apicName
  location: location
  tags: commonTags
  identity: { type: 'SystemAssigned' }
  properties: {}
}

resource apimDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-apim-${resourceSuffix}'
  scope: apim
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'GatewayLogs'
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

output apimGatewayUrl string = apim.properties.gatewayUrl
output apimPortalUrl string = apim.properties.portalUrl
output apiCenterName string = apiCenter.name
output logAnalyticsWorkspaceId string = logAnalytics.id
