    }
    }

    // Security
    publicNetworkAccess: 'Disabled'
    isVirtualNetworkFilterEnabled: enableNetworkSecurity

    // Capabilities
    capabilities: [
      {
        name: 'EnableServerless'
      }
    ]

    // Managed Identity
    identity: {
      type: 'SystemAssigned'
    }
  }
}

// Cosmos DB Database
resource cosmosDatabase 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' = if (enableCosmosDb) {
  parent: cosmosAccount
  name: cosmosDbName
  properties: {
    resource: {
      id: cosmosDbName
    }
  }
}

// Cosmos DB Container for metadata
resource metadataContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = if (enableCosmosDb) {
  parent: cosmosDatabase
  name: 'metadata'
  properties: {
    resource: {
      id: 'metadata'
      partitionKey: {
        paths: ['/dataLakeZone']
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
      uniqueKeyPolicy: {
        uniqueKeys: []
      }
    }
    options: enableCosmosAutoscale ? {
      autoscaleSettings: {
        maxThroughput: cosmosMaxThroughput
      }
    } : {
      throughput: 400
    }
  }
}

// Cosmos DB Diagnostics
resource cosmosDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableCosmosDb) {
  name: 'cosmos-diagnostics'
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
// OUTPUTS
// ============================================================================

@description('Storage account name')
output storageAccountName string = storageAccount.name

@description('Storage account ID')
output storageAccountId string = storageAccount.id

@description('Log Analytics workspace ID')
output logAnalyticsWorkspaceId string = logAnalytics.id

@description('Cosmos DB account name')
output cosmosAccountName string = enableCosmosDb ? cosmosAccount.name : ''

@description('Cosmos DB account ID')
output cosmosAccountId string = enableCosmosDb ? cosmosAccount.id : ''

@description('Key Vault name')
output keyVaultName string = enableKeyVault ? keyVault.name : ''

@description('VNet ID')
output vnetId string = enableNetworkSecurity ? vnet.id : ''
