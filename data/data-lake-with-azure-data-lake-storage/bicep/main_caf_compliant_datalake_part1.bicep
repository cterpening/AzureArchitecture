// Data Lake with Cosmos DB - CAF Compliant Integration
// Integrates: Network Security Module + Key Vault Module + Cosmos DB Module
// Provides: Multi-tier data lake with metadata store (Cosmos DB) and file storage (ADLS)

targetScope = 'resourceGroup'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Project name')
param projectName string = 'datalake'

@description('Environment (dev/test/stage/prod)')
@allowed(['dev', 'test', 'stage', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Tags')
param tags object = {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
}

// Storage Parameters
@description('Storage replication type')
@allowed(['LRS', 'GRS', 'RAGRS', 'ZRS', 'GZRS', 'RAGZRS'])
param storageReplicationType string = 'GRS'

@description('Storage access tier')
@allowed(['Hot', 'Cool'])
param storageAccessTier string = 'Hot'

@description('Data lake containers')
param containerNames array = [
  'raw'
  'curated'
  'consumption'
  'archive'
]

// Networking Parameters
@description('Enable network security module')
param enableNetworkSecurity bool = true

@description('VNet address space')
param vnetAddressSpace string = '10.0.0.0/16'

@description('Enable Cosmos DB')
param enableCosmosDb bool = true

@description('Cosmos DB database name')
param cosmosDbName string = 'DataLakeMetadata'

@description('Cosmos DB secondary region')
param cosmosDbSecondaryRegion string = ''

@description('Enable Cosmos DB autoscale')
param enableCosmosAutoscale bool = true

@description('Cosmos DB max throughput')
param cosmosMaxThroughput int = 10000

// Monitoring Parameters
@description('Log Analytics retention days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Enable Key Vault')
param enableKeyVault bool = true

// ============================================================================
// VARIABLES
// ============================================================================

var uniqueSuffix = uniqueString(resourceGroup().id)
var commonTags = union(tags, {
  CreatedDate: utcNow('u')
  Region: location
})

// ============================================================================
// RESOURCES: SHARED (Global)
// ============================================================================

// Log Analytics (shared across all components)
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${projectName}-${environment}-${uniqueSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Application Insights
resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-${projectName}-${environment}-${uniqueSuffix}'
  location: location
  tags: commonTags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// ============================================================================
// RESOURCES: NETWORKING (Network Security Module pattern)
// ============================================================================

resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = if (enableNetworkSecurity) {
  name: 'vnet-${projectName}-${environment}'
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'storage-subnet'
        properties: {
          addressPrefix: cidrSubnet(vnetAddressSpace, 24, 0)
        }
      }
      {
        name: 'cosmos-subnet'
        properties: {
          addressPrefix: cidrSubnet(vnetAddressSpace, 24, 1)
        }
      }
      {
        name: 'compute-subnet'
        properties: {
          addressPrefix: cidrSubnet(vnetAddressSpace, 24, 2)
        }
      }
    ]
  }
}

// NSG for storage (allow from compute subnet only)
resource nsgStorage 'Microsoft.Network/networkSecurityGroups@2023-05-01' = if (enableNetworkSecurity) {
  name: 'nsg-${projectName}-storage'
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowFromComputeSubnet'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: cidrSubnet(vnetAddressSpace, 24, 2)
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
        }
      }
    ]
  }
}

// ============================================================================
// RESOURCES: KEY VAULT
// ============================================================================

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = if (enableKeyVault) {
  name: 'kv-${projectName}-${environment}-${uniqueSuffix}'
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: environment == 'prod' ? 'premium' : 'standard'
    }
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: environment == 'prod'
    enableRbacAuthorization: true
    accessPolicies: []
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// Key Vault Diagnostics
resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableKeyVault) {
  name: 'kv-diagnostics'
  scope: keyVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'AuditEvent'
        enabled: true
      }
    ]
  }
}

// ============================================================================
// RESOURCES: STORAGE (ADLS)
// ============================================================================

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'st${projectName}${environment}${uniqueSuffix}'
  location: location
  tags: commonTags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_${storageReplicationType}'
  }
  properties: {
    accessTier: storageAccessTier
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

// Blob Services with soft delete
resource blobServices 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    // Gen2 accounts use hierarchical namespaces, which support soft delete.
    isVersioningEnabled: false
    deleteRetentionPolicy: {
      enabled: true
      days: 30
    }
    containerDeleteRetentionPolicy: {
      enabled: true
      days: 30
    }
  }
}

// Data Lake containers
resource dataLakeContainers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = [for containerName in containerNames: {
  parent: blobServices
  name: containerName
  properties: {
    publicAccess: 'None'
  }
}]

// Storage Diagnostics
resource storageDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'storage-diagnostics'
  scope: storageAccount
  properties: {
    workspaceId: logAnalytics.id
    metrics: [
      {
        category: 'Transaction'
        enabled: true
        timeGrain: 'PT1M'
      }
    ]
  }
}

// ============================================================================
// RESOURCES: COSMOS DB (Metadata & Processed Data)
// ============================================================================

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = if (enableCosmosDb) {
  name: 'cosmos-${projectName}-${environment}-${uniqueSuffix}'
  location: location
  tags: commonTags
  kind: 'GlobalDocumentDB'
  properties: {
    // Multi-region for HA
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: true
      }
    ] + (empty(cosmosDbSecondaryRegion) ? [] : [
      {
        locationName: cosmosDbSecondaryRegion
        failoverPriority: 1
        isZoneRedundant: true
      }
    ])

    databaseAccountOfferType: 'Standard'
    automaticFailoverEnabled: true
    enableMultipleWriteLocations: !empty(cosmosDbSecondaryRegion)

    // Consistency
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
      maxStalenessPrefix: 100
      maxIntervalInSeconds: 5
    }

    // Backup
    backup: {
      type: 'Continuous'
      continuousModeProperties: {
        backupIntervalInMinutes: 60
        backupRetentionIntervalInHours: 1440  // 60 days
