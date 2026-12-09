// Existing Microsoft classic CDN profiles only. The module reads the deployed profile before updating it.
// Use the original resource group and names. New classic profiles and domains are closed to onboarding.
targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'cdn-static-site'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center')
param costCenter string = 'CC-WEB-001'

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Public'
}
var prefix = 'cdn-static-${environment}'

// ---------------------------------------------------------------------------
// Storage Account with Static Website
// ---------------------------------------------------------------------------
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: take('st${replace(prefix, '-', '')}', 24)
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    allowBlobPublicAccess: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

// ---------------------------------------------------------------------------
// CDN Profile
// ---------------------------------------------------------------------------
// Preserve the existing profile timeout. Use 60 seconds if Azure returns no configured value.
module cdnProfileAvm 'br/public:avm/res/cdn/profile:0.20.0' = {
  name: 'avm-${uniqueString(deployment().name, 'cdnp-${prefix}', 'cdnProfile')}'
  params: {
    originResponseTimeoutSeconds: cdnProfile.properties.originResponseTimeoutSeconds ?? 60
    name: 'cdnp-${prefix}'
    location: 'global'
    tags: tags
    sku: 'Standard_Microsoft'
    enableTelemetry: enableAvmTelemetry
  }
}

resource cdnProfile 'Microsoft.Cdn/profiles@2021-06-01' existing = {
  name: 'cdnp-${prefix}'
}

// ---------------------------------------------------------------------------
// CDN Endpoint
// ---------------------------------------------------------------------------
resource cdnEndpoint 'Microsoft.Cdn/profiles/endpoints@2021-06-01' = {
  name: 'cdne-${prefix}'
  parent: cdnProfile
  location: 'global'
  tags: tags
  properties: {
    originHostHeader: replace(replace(storageAccount.properties.primaryEndpoints.web, 'https://', ''), '/', '')
    isHttpAllowed: false
    isHttpsAllowed: true
    origins: [
      {
        name: 'blob-static-origin'
        properties: {
          hostName: replace(replace(storageAccount.properties.primaryEndpoints.web, 'https://', ''), '/', '')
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
                matchValues: [
                  'HTTP'
                ]
              }
            }
          ]
          actions: [
            {
              name: 'UrlRedirect'
              parameters: {
                typeName: 'DeliveryRuleUrlRedirectActionParameters'
                redirectType: 'Found'
                destinationProtocol: 'Https'
              }
            }
          ]
        }
      ]
    }
  }
  dependsOn: [
    cdnProfileAvm
  ]
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${prefix}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output storageAccountName string = storageAccount.name
output staticWebsiteUrl string = storageAccount.properties.primaryEndpoints.web
output cdnEndpointHostname string = cdnEndpoint.properties.hostName
output logAnalyticsId string = logAnalytics.id
