targetScope = 'resourceGroup'

param cosmosAccountName string
param redisName string
param storageAccountName string
param eventhubNamespaceName string
param location string
param cosmosConsistencyLevel string
param cosmosAdditionalRegions array
param redisSku string
param redisFamily string
param redisCapacity int
param eventhubSku string
param eventhubCapacity int
param logAnalyticsWorkspaceId string
param tags object

// ---------------------------------------------------------------------------
// Cosmos DB
// ---------------------------------------------------------------------------

var primaryRegion = {
  locationName: location
  failoverPriority: 0
  isZoneRedundant: false
}

var additionalRegions = [for (region, i) in cosmosAdditionalRegions: {
  locationName: region
  failoverPriority: i + 1
  isZoneRedundant: false
}]

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = {
  name: cosmosAccountName
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    databaseAccountOfferType: 'Standard'
    consistencyPolicy: {
      defaultConsistencyLevel: cosmosConsistencyLevel
    }
    locations: concat([primaryRegion], additionalRegions)
    backupPolicy: {
      type: 'Periodic'
      periodicModeProperties: {
        backupIntervalInMinutes: 240
        backupRetentionIntervalInHours: 720
      }
    }
  }
}

resource gameDb 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' = {
  parent: cosmosAccount
  name: 'game-db'
  properties: {
    resource: { id: 'game-db' }
  }
}

resource playersContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: gameDb
  name: 'players'
  properties: {
    resource: {
      id: 'players'
      partitionKey: {
        paths: ['/playerId']
        kind: 'Hash'
      }
    }
    options: {
      autoscaleSettings: { maxThroughput: 4000 }
    }
  }
}

resource gameSessionsContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: gameDb
  name: 'game-sessions'
  properties: {
    resource: {
      id: 'game-sessions'
      partitionKey: {
        paths: ['/sessionId']
        kind: 'Hash'
      }
      defaultTtl: 86400
    }
    options: {
      autoscaleSettings: { maxThroughput: 4000 }
    }
  }
}

resource leaderboardContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: gameDb
  name: 'leaderboard'
  properties: {
    resource: {
      id: 'leaderboard'
      partitionKey: {
        paths: ['/gameMode']
        kind: 'Hash'
      }
      indexingPolicy: {
        compositeIndexes: [
          [
            { path: '/gameMode', order: 'ascending' }
            { path: '/score', order: 'descending' }
          ]
        ]
      }
    }
    options: {
      autoscaleSettings: { maxThroughput: 4000 }
    }
  }
}

resource inventoryContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: gameDb
  name: 'inventory'
  properties: {
    resource: {
      id: 'inventory'
      partitionKey: {
        paths: ['/playerId']
        kind: 'Hash'
      }
    }
    options: {
      autoscaleSettings: { maxThroughput: 4000 }
    }
  }
}

resource cosmosDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-cosmos'
  scope: cosmosAccount
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      { category: 'DataPlaneRequests', enabled: true }
      { category: 'QueryRuntimeStatistics', enabled: true }
      { category: 'PartitionKeyStatistics', enabled: true }
    ]
    metrics: [
      { category: 'Requests', enabled: true }
    ]
  }
}

// ---------------------------------------------------------------------------
// Redis Cache
// ---------------------------------------------------------------------------

resource redis 'Microsoft.Cache/Redis@2023-08-01' = {
  name: redisName
  location: location
  tags: tags
  properties: {
    sku: {
      name: redisSku
      family: redisFamily
      capacity: redisCapacity
    }
    minimumTlsVersion: '1.2'
    enableNonSslPort: false
    redisConfiguration: {
      'maxmemory-policy': 'allkeys-lru'
    }
  }
}

resource redisDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-redis'
  scope: redis
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

// ---------------------------------------------------------------------------
// Event Hubs
// ---------------------------------------------------------------------------

resource eventhubNamespace 'Microsoft.EventHub/namespaces@2023-01-01-preview' = {
  name: eventhubNamespaceName
  location: location
  tags: tags
  sku: {
    name: eventhubSku
    tier: eventhubSku
    capacity: eventhubCapacity
  }
  properties: {
    isAutoInflateEnabled: true
    maximumThroughputUnits: 10
  }
}

resource hubTelemetry 'Microsoft.EventHub/namespaces/eventhubs@2023-01-01-preview' = {
  parent: eventhubNamespace
  name: 'telemetry'
  properties: {
    partitionCount: 8
    messageRetentionInDays: 3
  }
}

resource hubMatchmaking 'Microsoft.EventHub/namespaces/eventhubs@2023-01-01-preview' = {
  parent: eventhubNamespace
  name: 'matchmaking'
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
}

resource hubAudit 'Microsoft.EventHub/namespaces/eventhubs@2023-01-01-preview' = {
  parent: eventhubNamespace
  name: 'audit'
  properties: {
    partitionCount: 4
    messageRetentionInDays: 7
  }
}

resource authRuleSend 'Microsoft.EventHub/namespaces/authorizationRules@2023-01-01-preview' = {
  parent: eventhubNamespace
  name: 'game-servers-send'
  properties: {
    rights: ['Send']
  }
}

resource authRuleListen 'Microsoft.EventHub/namespaces/authorizationRules@2023-01-01-preview' = {
  parent: eventhubNamespace
  name: 'analytics-listen'
  properties: {
    rights: ['Listen']
  }
}

// ---------------------------------------------------------------------------
// Storage
// ---------------------------------------------------------------------------

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  identity: { type: 'SystemAssigned' }
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    accessTier: 'Hot'
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
    isVersioningEnabled: true
    cors: {
      corsRules: [
        {
          allowedOrigins: ['*']
          allowedMethods: ['GET', 'HEAD', 'OPTIONS']
          allowedHeaders: ['*']
          exposedHeaders: ['*']
          maxAgeInSeconds: 3600
        }
      ]
    }
  }
}

resource containerGameAssets 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'game-assets'
  properties: {
    publicAccess: 'Blob'
  }
}

resource containerPlayerSaves 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'player-saves'
  properties: {
    publicAccess: 'None'
  }
}

resource containerTelemetryArchive 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'telemetry-archive'
  properties: {
    publicAccess: 'None'
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output cosmosAccountEndpoint string = cosmosAccount.properties.documentEndpoint
output cosmosAccountId string = cosmosAccount.id
output redisHostname string = redis.properties.hostName
output redisId string = redis.id
@secure()
output redisPrimaryConnectionString string = '${redis.properties.hostName}:${redis.properties.sslPort},password=${redis.listKeys().primaryKey},ssl=True,abortConnect=False'
@secure()
output cosmosPrimaryConnectionString string = cosmosAccount.listConnectionStrings().connectionStrings[0].connectionString
output eventhubNamespaceName string = eventhubNamespace.name
@secure()
output eventhubSendConnectionString string = authRuleSend.listKeys().primaryConnectionString
output storageAccountName string = storageAccount.name
output storagePrimaryBlobHost string = replace(replace(storageAccount.properties.primaryEndpoints.blob, 'https://', ''), '/', '')
output storagePrimaryBlobEndpoint string = storageAccount.properties.primaryEndpoints.blob
