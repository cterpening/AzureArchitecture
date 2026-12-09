@description('Region for the origin storage and optional monitoring.')
param location string = 'eastus2'
param environment string = 'prod'
param owner string = 'web-team@example.com'
param costCenter string = 'CC-WEB-003'

@allowed(['existing', 'blob-website', 'static-web-app-media'])
param originKind string = 'existing'
@description('DNS hostname of a public HTTPS origin. In either storage mode, supplying this reuses the existing origin.')
param existingOriginHostName string = ''
@description('Optional globally unique endpoint name.')
param endpointName string = ''
param staticWebAppLocation string = 'eastus2'
@allowed(['Free', 'Standard'])
param staticWebAppSku string = 'Standard'
param enableMonitoring bool = false
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'front-door-cdn'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'public'
}
var createStorage = empty(existingOriginHostName) && originKind != 'existing'
var createApp = createStorage && originKind == 'static-web-app-media'
var suffix = uniqueString(resourceGroup().id, originKind)
var originHost = !empty(existingOriginHostName)
  ? existingOriginHostName
  : originKind == 'existing'
      ? fail('Supply existingOriginHostName for an existing origin.')
      : replace(
          replace(
            originKind == 'blob-website'
              ? storage!.properties.primaryEndpoints.web!
              : storage!.properties.primaryEndpoints.blob!,
            'https://',
            ''
          ),
          '/',
          ''
        )

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = if (createStorage) {
  name: 'stafd${suffix}'
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: originKind == 'blob-website' ? 'Standard_LRS' : 'Standard_GRS'
  }
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: originKind == 'static-web-app-media'
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2025-08-01' = if (createStorage) {
  parent: storage
  name: 'default'
  properties: originKind == 'blob-website'
    ? {
        staticWebsite: {
          enabled: true
          indexDocument: 'index.html'
          errorDocument404Path: '404.html'
        }
      }
    : {
        deleteRetentionPolicy: {
          enabled: true
          days: 7
        }
        cors: {
          corsRules: [
            {
              allowedHeaders: ['*']
              allowedMethods: ['GET', 'HEAD', 'OPTIONS']
              allowedOrigins: ['*']
              exposedHeaders: ['ETag']
              maxAgeInSeconds: 3600
            }
          ]
        }
      }
}

resource media 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = if (createApp) {
  parent: blobService
  name: 'media'
  properties: {
    publicAccess: 'Blob'
  }
}

resource app 'Microsoft.Web/staticSites@2023-12-01' = if (createApp) {
  name: 'swa-${suffix}'
  location: staticWebAppLocation
  tags: tags
  sku: {
    name: staticWebAppSku
    tier: staticWebAppSku
  }
  properties: {
    buildProperties: {
      skipGithubActionWorkflowGeneration: true
    }
  }
}

// Front Door waits 60 seconds for the origin response when the starter omits the timeout.
module afdProfileAvm 'br/public:avm/res/cdn/profile:0.20.0' = {
  name: 'avm-${uniqueString(deployment().name, 'afd-cdn-${environment}', 'afdProfile')}'
  params: {
    name: 'afd-cdn-${environment}'
    location: 'global'
    tags: tags
    sku: 'Standard_AzureFrontDoor'
    enableTelemetry: enableAvmTelemetry
  }
}

resource afdProfile 'Microsoft.Cdn/profiles@2023-05-01' existing = {
  name: 'afd-cdn-${environment}'
}

resource afdEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2023-05-01' = {
  parent: afdProfile
  name: !empty(endpointName) ? endpointName : (originKind == 'existing' ? 'ep-${environment}' : 'ep-${suffix}')
  location: 'global'
  tags: tags
  properties: {
    enabledState: 'Enabled'
  }
  dependsOn: [
    afdProfileAvm
  ]
}

resource originGroup 'Microsoft.Cdn/profiles/originGroups@2023-05-01' = {
  parent: afdProfile
  name: 'og-main'
  properties: {
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
    }
  }
  dependsOn: [
    afdProfileAvm
  ]
}

resource origin 'Microsoft.Cdn/profiles/originGroups/origins@2023-05-01' = {
  parent: originGroup
  name: 'origin-main'
  properties: {
    hostName: originHost
    originHostHeader: originHost
    enforceCertificateNameCheck: true
    httpPort: 80
    httpsPort: 443
    priority: 1
    weight: 1000
    enabledState: 'Enabled'
  }
  // The website endpoint becomes available when static hosting is enabled.
  dependsOn: [
    blobService
  ]
}

resource route 'Microsoft.Cdn/profiles/afdEndpoints/routes@2023-05-01' = {
  parent: afdEndpoint
  name: 'route-main'
  properties: {
    originGroup: {
      id: originGroup.id
    }
    supportedProtocols: ['Http', 'Https']
    patternsToMatch: [originKind == 'static-web-app-media' ? '/media/*' : '/*']
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    linkToDefaultDomain: 'Enabled'
    enabledState: 'Enabled'
    ...(originKind == 'existing'
      ? {}
      : {
          cacheConfiguration: {
            queryStringCachingBehavior: originKind == 'static-web-app-media' ? 'IgnoreQueryString' : 'UseQueryString'
          }
        })
  }
  dependsOn: [
    origin
  ]
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: 'log-afd-${suffix}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource diagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'diag-azure-front-door-cdn'
  scope: afdProfile
  properties: {
    workspaceId: workspace.id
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
  dependsOn: [
    afdProfileAvm
  ]
}

output afdEndpointHostname string = afdEndpoint.properties.hostName
output originHostName string = originHost
output storageAccountName string = createStorage ? storage.name : ''
output staticWebAppHostname string = createApp ? app!.properties.defaultHostname : ''
