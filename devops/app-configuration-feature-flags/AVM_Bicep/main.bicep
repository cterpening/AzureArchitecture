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

@description('App Configuration SKU')
@allowed(['free', 'standard'])
param sku string = 'standard'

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
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var appConfigName = 'appcs-${projectName}-${environment}-${resourceSuffix}'
var identityName = 'id-${projectName}-appconfig-${resourceSuffix}'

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
// User-Assigned Identity
// ---------------------------------------------------------------------------

resource appConfigIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

// ---------------------------------------------------------------------------
// Key Vault
// ---------------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// App Configuration Store
// ---------------------------------------------------------------------------

// Free stores have zero soft-delete retention. Standard stores use the original seven days.
module appConfigAvm 'br/public:avm/res/app-configuration/configuration-store:0.10.2' = {
  name: 'avm-${uniqueString(deployment().name, appConfigName, 'appConfig')}'
  params: {
    softDeleteRetentionInDays: 7
    name: appConfigName
    location: location
    tags: commonTags
    enablePurgeProtection: false
    managedIdentities: {
      userAssignedResourceIds: [
        appConfigIdentity.id
      ]
    }
    sku: toLower(sku) == 'free' ? 'Free' : 'Standard'
    disableLocalAuth: true
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource appConfig 'Microsoft.AppConfiguration/configurationStores@2023-03-01' existing = {
  name: appConfigName
}

// Seed key-value: api:baseUrl
resource kvApiBaseUrl 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: 'api:baseUrl$${environment}'
  parent: appConfig
  properties: {
    value: 'https://api.${projectName}.example.com'
    contentType: 'text/plain'
  }
  dependsOn: [
    appConfigAvm
  ]
}

// Seed key-value: api:maxRetryCount
resource kvMaxRetry 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: 'api:maxRetryCount$${environment}'
  parent: appConfig
  properties: {
    value: '3'
    contentType: 'application/json'
  }
  dependsOn: [
    appConfigAvm
  ]
}

// Feature flag: BetaUI (disabled)
resource ffBetaUI 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: '.appconfig.featureflag~2FBetaUI$${environment}'
  parent: appConfig
  properties: {
    contentType: 'application/vnd.microsoft.appconfig.ff+json;charset=utf-8'
    value: '{"id":"BetaUI","description":"Enables the redesigned beta UI experience","enabled":false}'
  }
  dependsOn: [
    appConfigAvm
  ]
}

// Feature flag: DarkMode (enabled)
resource ffDarkMode 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: '.appconfig.featureflag~2FDarkMode$${environment}'
  parent: appConfig
  properties: {
    contentType: 'application/vnd.microsoft.appconfig.ff+json;charset=utf-8'
    value: '{"id":"DarkMode","description":"Enables dark mode theme for all users","enabled":true}'
  }
  dependsOn: [
    appConfigAvm
  ]
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource appConfigDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-appcs-${resourceSuffix}'
  scope: appConfig
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'Audit'
        enabled: true
      }
      {
        category: 'HttpRequest'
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
    appConfigAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output appConfigurationId string = appConfig.id
output appConfigurationEndpoint string = appConfig.properties.endpoint
output userAssignedIdentityId string = appConfigIdentity.id
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
