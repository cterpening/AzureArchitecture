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

@description('Redis Cache SKU (Basic, Standard, Premium)')
@allowed(['Basic', 'Standard', 'Premium'])
param redisSku string = 'Standard'

@description('Redis Cache capacity (0-6 for C family, 1-4 for P family)')
param redisCapacity int = 1

@description('Redis Cache family (C or P)')
param redisFamily string = 'C'

@description('Owner tag value')
param owner string = 'App-Team'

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
var appInsightsName = 'appi-${projectName}-${environment}-${resourceSuffix}'
var redisName = 'redis-${projectName}-${environment}-${resourceSuffix}'
var appServicePlanName = 'asp-${projectName}-${environment}-${resourceSuffix}'
var webAppName = 'app-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'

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
// Azure Cache for Redis
// ---------------------------------------------------------------------------

// The module uses Redis 6, preserves access-key authentication and requests no availability zones. Premium uses one replica unless the original specifies another count.
var skuByFamily = {
  C: { Basic: 'Basic', Standard: 'Standard' }
  P: { Premium: 'Premium' }
}

module redisCacheAvm 'br/public:avm/res/cache/redis:0.18.1' = {
  name: 'avm-${uniqueString(deployment().name, redisName, 'redisCache')}'
  params: {
    skuName: skuByFamily[redisFamily][redisSku]
    capacity: redisCapacity
    replicasPerPrimary: 1
    replicasPerMaster: 1
    availabilityZones: []
    name: redisName
    location: location
    tags: commonTags
    enableNonSslPort: false
    minimumTlsVersion: '1.2'
    redisConfiguration: {
      'maxmemory-reserved': '50'
      'maxmemory-delta': '50'
      'maxmemory-policy': 'allkeys-lru'
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource redisCache 'Microsoft.Cache/Redis@2023-04-01' existing = {
  name: redisName
}

// ---------------------------------------------------------------------------
// App Service Plan + Web App (Redis consumer)
// ---------------------------------------------------------------------------

resource appServicePlan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: appServicePlanName
  location: location
  tags: commonTags
  kind: 'linux'
  properties: {
    reserved: true
  }
  sku: {
    name: 'B2'
  }
}

resource webApp 'Microsoft.Web/sites@2022-09-01' = {
  name: webAppName
  location: location
  tags: commonTags
  kind: 'app,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    siteConfig: {
      linuxFxVersion: 'NODE|24-lts'
      alwaysOn: true
      appSettings: [
        {
          name: 'REDIS_HOST'
          value: redisCache.properties.hostName
        }
        {
          name: 'REDIS_PORT'
          value: string(redisCache.properties.sslPort)
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsights.properties.ConnectionString
        }
      ]
    }
    httpsOnly: true
  }
  dependsOn: [
    redisCacheAvm
  ]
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
// Diagnostic settings
// ---------------------------------------------------------------------------

resource redisDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-redis-${resourceSuffix}'
  scope: redisCache
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ConnectedClientList'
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
    redisCacheAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output redisCacheId string = redisCache.id
output redisHostname string = redisCache.properties.hostName
output redisSslPort int = redisCache.properties.sslPort
output webAppHostname string = webApp.properties.defaultHostName
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
