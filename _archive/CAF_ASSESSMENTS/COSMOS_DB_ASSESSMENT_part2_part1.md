# Cosmos DB Assessment - Part 2: CAF-Compliant Implementation

## Complete Bicep Module

### cosmos-db-security-module/bicep/main.bicep

```bicep
targetScope = 'resourceGroup'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Cosmos DB account name')
param accountName string

@description('Azure region')
param location string = resourceGroup().location

@description('Secondary region for geo-replication')
param secondaryLocation string = ''

@description('Database name')
param databaseName string

@description('Environment (dev/staging/prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Consistency level')
@allowed(['Strong', 'BoundedStaleness', 'Session', 'ConsistentPrefix', 'Eventual'])
param consistencyLevel string = 'Session'

@description('Enable autoscale')
param enableAutoscale bool = true

@description('Max RU/s for autoscale')
@minValue(4000)
@maxValue(1000000)
param maxThroughput int = 4000

@description('Enable private endpoints')
param enablePrivateEndpoint bool = true

@description('Subnet ID for private endpoint')
param privateEndpointSubnetId string = ''

@description('VNet ID for private DNS')
param vnetId string = ''

@description('Enable CMK encryption')
param enableCMKEncryption bool = true

@description('Key Vault Key ID for CMK')
param keyVaultKeyId string = ''

@description('Log Analytics workspace ID')
param logAnalyticsWorkspaceId string = ''

@description('Tags')
param tags object = {}

// ============================================================================
// VARIABLES
// ============================================================================

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
  CreatedDate: utcNow('u')
})

// ============================================================================
// RESOURCES: COSMOS DB ACCOUNT
// ============================================================================

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = {
  name: accountName
  location: location
  tags: commonTags
  kind: 'GlobalDocumentDB'
  properties: {
    // Consistency
    consistencyPolicy: {
      defaultConsistencyLevel: consistencyLevel
      maxStalenessPrefix: 100
      maxIntervalInSeconds: 5
    }

    // Multi-region with automatic failover
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: true
      }
    ] + (empty(secondaryLocation) ? [] : [
      {
        locationName: secondaryLocation
        failoverPriority: 1
        isZoneRedundant: true
      }
    ])

    databaseAccountOfferType: 'Standard'
    automaticFailoverEnabled: true
    enableMultipleWriteLocations: !empty(secondaryLocation)

    // SECURITY: CMK Encryption
    keyVaultKeyUri: enableCMKEncryption ? keyVaultKeyId : null

    // SECURITY: Network isolation
    publicNetworkAccess: 'Disabled'
    isVirtualNetworkFilterEnabled: enablePrivateEndpoint

    // BACKUP: Continuous with extended retention
    backup: {
      type: 'Continuous'
      continuousModeProperties: {
        backupIntervalInMinutes: 60
        backupRetentionIntervalInHours: 2160  // 90 days
      }
    }

    // CAPABILITIES
    capabilities: [
      {
        name: 'EnableServerless'
      }
      {
        name: 'EnableCassandra'
      }
    ]

    // SECURITY: Managed Identity
    identity: {
      type: 'SystemAssigned'
    }
  }
}

// ============================================================================
// RESOURCES: DATABASE & CONTAINERS
// ============================================================================

resource cosmosDatabase 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' = {
  parent: cosmosAccount
  name: databaseName
  properties: {
    resource: {
      id: databaseName
    }
  }
}

// Example container with autoscale
resource exampleContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: cosmosDatabase
  name: 'example-container'
  properties: {
    resource: {
      id: 'example-container'
      partitionKey: {
        paths: ['/partitionKey']
        kind: 'Hash'
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        includedPaths: [
          {
            path: '/*'
          }
        ]
        excludedPaths: [
          {
            path: '/\"_etag\"/'
          }
        ]
      }
      defaultTtl: 2592000  // 30 days
      uniqueKeyPolicy: {
        uniqueKeys: []
      }
    }
    options: enableAutoscale ? {
      autoscaleSettings: {
        maxThroughput: maxThroughput
      }
    } : {
      throughput: 400
    }
  }
}

// ============================================================================
// RESOURCES: PRIVATE ENDPOINT
// ============================================================================

resource privateEndpoint 'Microsoft.Network/privateEndpoints@2023-05-01' = if (enablePrivateEndpoint && !empty(privateEndpointSubnetId)) {
  name: '${accountName}-pe'
  location: location
  tags: commonTags
  properties: {
    subnet: {
      id: privateEndpointSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: '${accountName}-connection'
        properties: {
          privateLinkServiceId: cosmosAccount.id
          groupIds: ['Sql']
        }
      }
    ]
  }
}

resource privateDnsZone 'Microsoft.Network/privateDnsZones@2020-06-01' = if (enablePrivateEndpoint && !empty(vnetId)) {
  name: 'privatelink.documents.azure.com'
  location: 'global'
  tags: commonTags
}

resource dnsZoneLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = if (enablePrivateEndpoint && !empty(vnetId)) {
  parent: privateDnsZone
  name: '${accountName}-link'
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: vnetId
    }
  }
}

resource dnsGroupConfig 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-05-01' = if (enablePrivateEndpoint && !empty(privateEndpointSubnetId)) {
  parent: privateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'config'
        properties: {
          privateDnsZoneId: privateDnsZone.id
        }
      }
    ]
  }
}

// ============================================================================
// RESOURCES: DIAGNOSTICS & MONITORING
// ============================================================================

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${accountName}-diagnostics'
  scope: cosmosAccount
  properties: {
    workspaceId: logAnalyticsWorkspaceId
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
        category: 'PartitionKeyStatistics'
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
        timeGrain: 'PT1M'
      }
    ]
  }
}

// ============================================================================
// RESOURCES: MONITORING ALERTS
// ============================================================================

resource ruHighAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${accountName}-ru-high'
  location: 'global'
  tags: commonTags
  properties: {
    description: 'Alert when RU/s consumption exceeds 80%'
    severity: 2
    enabled: true
    scopes: [cosmosAccount.id]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'High RU Consumption'
          metricName: 'ConsumedThroughput'
          metricNamespace: 'Microsoft.DocumentDB/databaseAccounts'
          operator: 'GreaterThan'
          threshold: maxThroughput * 0.8
          timeAggregation: 'Average'
        }
      ]
    }
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Cosmos DB Account ID')
output accountId string = cosmosAccount.id

@description('Cosmos DB Account Name')
output accountName string = cosmosAccount.name

@description('Cosmos DB Endpoint')
output endpoint string = cosmosAccount.properties.documentEndpoint

@description('Database ID')
output databaseId string = cosmosDatabase.id

@description('Private Endpoint ID')
output privateEndpointId string = enablePrivateEndpoint && !empty(privateEndpointSubnetId) ? privateEndpoint.id : ''
```

---

## 