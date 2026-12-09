@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for most resources')
param location string = resourceGroup().location

@description('Static Web App location — must be a supported SWA region')
@allowed(['centralus', 'eastus2', 'eastasia', 'westeurope', 'westus2'])
param swaLocation string = 'eastus2'

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('SWA SKU tier: Free or Standard')
@allowed(['Free', 'Standard'])
param swaSkuTier string = 'Standard'

@description('SKU of an existing Microsoft classic CDN profile.')
@allowed(['Standard_Microsoft'])
param cdnSku string = 'Standard_Microsoft'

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
  DataClassification: 'Public'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var storageAccountName = 'st${projectName}${resourceSuffix}'
var swaName = 'swa-${projectName}-${environment}-${resourceSuffix}'
var cdnProfileName = 'cdn-${projectName}-${environment}-${resourceSuffix}'
var cdnEndpointName = 'cdn-assets-${projectName}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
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

// ---------------------------------------------------------------------------
// Storage Account (static website + media assets)
// ---------------------------------------------------------------------------

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_GRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2025-08-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    staticWebsite: {
      enabled: true
      indexDocument: 'index.html'
      errorDocument404Path: '404.html'
    }
  }
}

resource mediaContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'media'
  properties: {
    publicAccess: 'Blob'
  }
}

// ---------------------------------------------------------------------------
// Azure Static Web App
// ---------------------------------------------------------------------------

module staticWebAppAvm 'br/public:avm/res/web/static-site:0.9.6' = {
  name: 'avm-${uniqueString(deployment().name, swaName, 'staticWebApp')}'
  params: {
    name: swaName
    location: swaLocation
    tags: commonTags
    sku: swaSkuTier
    stagingEnvironmentPolicy: 'Enabled'
    allowConfigFileUpdates: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource staticWebApp 'Microsoft.Web/staticSites@2023-01-01' existing = {
  name: swaName
}

// ---------------------------------------------------------------------------
// CDN Profile + endpoint
// ---------------------------------------------------------------------------

resource cdnProfile 'Microsoft.Cdn/profiles@2023-05-01' = {
  name: cdnProfileName
  location: 'global'
  tags: commonTags
  sku: {
    name: cdnSku
  }
}

resource cdnEndpoint 'Microsoft.Cdn/profiles/endpoints@2023-05-01' = {
  name: cdnEndpointName
  parent: cdnProfile
  location: 'global'
  tags: commonTags
  properties: {
    originHostHeader: '${storageAccountName}.blob.${az.environment().suffixes.storage}'
    isHttpAllowed: false
    isHttpsAllowed: true
    queryStringCachingBehavior: 'IgnoreQueryString'
    origins: [
      {
        name: 'blob-origin'
        properties: {
          hostName: '${storageAccountName}.blob.${az.environment().suffixes.storage}'
          httpsPort: 443
          enabled: true
        }
      }
    ]
    deliveryPolicy: {
      rules: [
        {
          name: 'EnforceHTTPS'
          order: 1
          conditions: [
            {
              name: 'RequestScheme'
              parameters: {
                typeName: 'DeliveryRuleRequestSchemeConditionParameters'
                operator: 'Equal'
                matchValues: ['HTTP']
              }
            }
          ]
          actions: [
            {
              name: 'UrlRedirect'
              parameters: {
                typeName: 'DeliveryRuleUrlRedirectActionParameters'
                redirectType: 'PermanentRedirect'
                destinationProtocol: 'Https'
              }
            }
          ]
        }
      ]
    }
  }
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource cdnDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-cdn-${resourceSuffix}'
  scope: cdnProfile
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'AzureCdnAccessLog'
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

output staticWebAppName string = staticWebApp.name
output staticWebAppDefaultHostName string = staticWebApp.properties.defaultHostname
output storageAccountName string = storageAccount.name
output storageStaticWebsiteUrl string = storageAccount.properties.primaryEndpoints.web
output cdnEndpointHostName string = cdnEndpoint.properties.hostName
output logAnalyticsWorkspaceId string = logAnalytics.id
