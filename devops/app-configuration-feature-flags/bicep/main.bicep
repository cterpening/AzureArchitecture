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

resource appConfig 'Microsoft.AppConfiguration/configurationStores@2023-03-01' = {
  name: appConfigName
  location: location
  tags: commonTags
  sku: {
    name: sku
  }
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${appConfigIdentity.id}': {}
    }
  }
  properties: {
    disableLocalAuth: true
    publicNetworkAccess: 'Enabled'
    softDeleteRetentionInDays: sku == 'standard' ? 7 : 0
  }
}

// Seed key-value: api:baseUrl
resource kvApiBaseUrl 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: 'api:baseUrl$${environment}'
  parent: appConfig
  properties: {
    value: 'https://api.${projectName}.example.com'
    contentType: 'text/plain'
  }
}

// Seed key-value: api:maxRetryCount
resource kvMaxRetry 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: 'api:maxRetryCount$${environment}'
  parent: appConfig
  properties: {
    value: '3'
    contentType: 'application/json'
  }
}

// Feature flag: BetaUI (disabled)
resource ffBetaUI 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: '.appconfig.featureflag~2FBetaUI$${environment}'
  parent: appConfig
  properties: {
    contentType: 'application/vnd.microsoft.appconfig.ff+json;charset=utf-8'
    value: '{"id":"BetaUI","description":"Enables the redesigned beta UI experience","enabled":false}'
  }
}

// Feature flag: DarkMode (enabled)
resource ffDarkMode 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  name: '.appconfig.featureflag~2FDarkMode$${environment}'
  parent: appConfig
  properties: {
    contentType: 'application/vnd.microsoft.appconfig.ff+json;charset=utf-8'
    value: '{"id":"DarkMode","description":"Enables dark mode theme for all users","enabled":true}'
  }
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
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output appConfigurationId string = appConfig.id
output appConfigurationEndpoint string = appConfig.properties.endpoint
output userAssignedIdentityId string = appConfigIdentity.id
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
