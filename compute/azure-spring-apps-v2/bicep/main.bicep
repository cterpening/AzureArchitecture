targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'spring-apps'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center')
param costCenter string = 'CC-APP-004'

@description('Tenant ID')
param tenantId string = subscription().tenantId

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------
var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var prefix = 'spring-${environment}'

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
// Azure Spring Apps Service
// ---------------------------------------------------------------------------
resource springApps 'Microsoft.AppPlatform/Spring@2023-12-01' = {
  name: 'asa-${prefix}'
  location: location
  tags: tags
  sku: {
    name: 'S0'
    tier: 'Standard'
  }
  properties: {
    zoneRedundant: false
  }
}

// ---------------------------------------------------------------------------
// Spring App
// ---------------------------------------------------------------------------
resource apiApp 'Microsoft.AppPlatform/Spring/apps@2023-12-01' = {
  name: 'api-service'
  parent: springApps
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    public: true
    httpsOnly: true
  }
}

// ---------------------------------------------------------------------------
// Spring App Deployment
// ---------------------------------------------------------------------------
resource apiDeployment 'Microsoft.AppPlatform/Spring/apps/deployments@2023-12-01' = {
  name: 'default'
  parent: apiApp
  sku: {
    name: 'S0'
    tier: 'Standard'
    capacity: 2
  }
  properties: {
    deploymentSettings: {
      resourceRequests: {
        cpu: '500m'
        memory: '1Gi'
      }
      environmentVariables: {}
      jvmOptions: '-Xmx512m'
      runtimeVersion: 'Java_17'
    }
    source: {
      type: 'Jar'
      relativePath: '<default>'
    }
  }
}

// ---------------------------------------------------------------------------
// Key Vault (RBAC)
// ---------------------------------------------------------------------------
resource keyVault 'Microsoft.KeyVault/vaults@2022-07-01' = {
  name: 'kv-${prefix}'
  location: location
  tags: tags
  properties: {
    tenantId: tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    softDeleteRetentionInDays: 7
    enableSoftDelete: true
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// Diagnostic Settings on Spring Apps
// ---------------------------------------------------------------------------
resource springDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-spring'
  scope: springApps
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

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output springAppsName string = springApps.name
output apiAppUrl string = apiApp.properties.url
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsId string = logAnalytics.id
