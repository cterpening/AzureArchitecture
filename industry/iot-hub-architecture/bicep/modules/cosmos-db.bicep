param accountName string
param location string

@allowed(['Eventual', 'Session', 'BoundedStaleness', 'Strong', 'ConsistentPrefix'])
param consistencyLevel string = 'Session'

param throughput int = 400
param logAnalyticsWorkspaceId string
param tags object = {}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = {
  name: accountName
  location: location
  kind: 'GlobalDocumentDB'
  properties: {
    consistencyPolicy: {
      defaultConsistencyLevel: consistencyLevel
      maxIntervalInSeconds: consistencyLevel == 'BoundedStaleness' ? 300 : null
      maxStalenessPrefix: consistencyLevel == 'BoundedStaleness' ? 100000 : null
    }
    databaseAccountOfferType: 'Standard'
    locations: [
      {
        locationName: location
        failoverPriority: 0
      }
    ]
    backupPolicy: {
      type: 'Periodic'
      periodicModeProperties: {
        backupIntervalInMinutes: 240
        backupRetentionIntervalInHours: 8
        backupStorageRedundancy: 'Local'
      }
    }
  }
  tags: tags
}

resource database 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-04-15' = {
  parent: cosmosAccount
  name: 'iotdb'
  properties: {
    resource: {
      id: 'iotdb'
    }
  }
}

resource deviceStateContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  parent: database
  name: 'device-state'
  properties: {
    resource: {
      id: 'device-state'
      partitionKey: {
        paths: ['/deviceId']
        kind: 'Hash'
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        includedPaths: [{ path: '/*' }]
        excludedPaths: [{ path: '/telemetry/?' }]
      }
      defaultTtl: 2592000
    }
    options: {
      throughput: throughput
    }
  }
}

resource deviceEventsContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  parent: database
  name: 'device-events'
  properties: {
    resource: {
      id: 'device-events'
      partitionKey: {
        paths: ['/deviceId']
        kind: 'Hash'
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        includedPaths: [{ path: '/*' }]
      }
      defaultTtl: 604800
    }
    options: {
      throughput: throughput
    }
  }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${accountName}'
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
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output accountName string = cosmosAccount.name
output accountId string = cosmosAccount.name
output endpoint string = cosmosAccount.properties.documentEndpoint
output databaseName string = database.name
output deviceStateContainerName string = deviceStateContainer.name
output deviceEventsContainerName string = deviceEventsContainer.name

@secure()
output primaryKey string = cosmosAccount.listKeys().primaryMasterKey

@secure()
output primarySqlConnectionString string = cosmosAccount.listConnectionStrings().connectionStrings[0].connectionString
