// =============================================================================
// Azure Cosmos DB Multi-Region Write
// Azure Architecture Center - CAF-aligned Bicep template
// =============================================================================

@description('Project name (lowercase alphanumeric, max 12 chars)')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Primary Azure region')
param location string = resourceGroup().location

@description('Resource name suffix')
param resourceSuffix string = ''

@description('Owner tag value')
param owner string = 'Data-Team'

@description('Cost center tag value')
param costCenter string = 'Data'

@description('Log Analytics retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Cosmos DB consistency level')
@allowed(['Eventual', 'ConsistentPrefix', 'Session', 'BoundedStaleness', 'Strong'])
param consistencyLevel string = 'Session'

@description('Secondary region for geo-replication')
param secondaryLocation string = 'westus'

@description('Enable multi-region writes')
param enableMultiWrite bool = true

// =============================================================================
// Variables
// =============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)

var cosmosName = 'cosmos-${projectName}-${environment}-${shortSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${shortSuffix}'
var identityName = 'id-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

// =============================================================================
// User-Assigned Managed Identity
// =============================================================================

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

// =============================================================================
// Log Analytics
// =============================================================================

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
  }
}

// =============================================================================
// Key Vault
// =============================================================================

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: tenant().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// =============================================================================
// Cosmos DB Account
// =============================================================================

// When unspecified, the account uses TLS 1.2, the public endpoint, key-based access, and periodic geo-redundant backups every four hours with eight hours of retention. Database throughput, account capacity mode, failover locations and consistency follow the original starter.
module cosmosAccountAvm 'br/public:avm/res/document-db/database-account:0.21.2' = {
  name: 'avm-${uniqueString(deployment().name, cosmosName, 'cosmosAccount')}'
  params: {
    disableLocalAuthentication: false
    disableKeyBasedMetadataWriteAccess: false
    enableBurstCapacity: false
    enableAutomaticFailover: false
    backupPolicyType: 'Periodic'
    backupStorageRedundancy: 'Geo'
    networkRestrictions: {
      publicNetworkAccess: 'Enabled'
    }
    failoverLocations: map(
      [
        {
          locationName: location
          failoverPriority: 0
          isZoneRedundant: false
        }
        {
          locationName: secondaryLocation
          failoverPriority: 1
          isZoneRedundant: false
        }
      ],
      place => union({ isZoneRedundant: false }, place)
    )
    defaultConsistencyLevel: consistencyLevel
    backupIntervalInMinutes: 240
    backupRetentionIntervalInHours: 8
    sqlDatabases: [
      {
        name: 'app-db'
      }
    ]
    name: cosmosName
    location: location
    tags: commonTags
    managedIdentities: {
      userAssignedResourceIds: [
        identity.id
      ]
    }
    databaseAccountOfferType: 'Standard'
    enableMultipleWriteLocations: enableMultiWrite
    enableTelemetry: enableAvmTelemetry
  }
}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' existing = {
  name: cosmosName
}

resource cosmosDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-cosmos-${projectName}-${environment}'
  scope: cosmosAccount
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'DataPlaneRequests'
        enabled: true
      }
      {
        category: 'QueryRuntimeStatistics'
        enabled: true
      }
      {
        category: 'ControlPlaneRequests'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Requests'
        enabled: true
      }
    ]
  }
  dependsOn: [
    cosmosAccountAvm
  ]
}

// =============================================================================
// Sample Database and Container
// =============================================================================

resource appDb 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' existing = {
  parent: cosmosAccount
  name: 'app-db'
}

resource itemsContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: appDb
  name: 'items'
  properties: {
    resource: {
      id: 'items'
      partitionKey: {
        paths: ['/id']
        kind: 'Hash'
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        includedPaths: [{ path: '/*' }]
      }
    }
    options: {
      throughput: 400
    }
  }
  dependsOn: [
    cosmosAccountAvm
  ]
}

// =============================================================================
// Outputs
// =============================================================================

output cosmosEndpoint string = cosmosAccount.properties.documentEndpoint
output cosmosAccountName string = cosmosAccount.name
output keyVaultUri string = keyVault.properties.vaultUri
output identityClientId string = identity.properties.clientId
output logAnalyticsWorkspaceId string = logAnalytics.id
