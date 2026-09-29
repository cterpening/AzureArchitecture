@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'db-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DB-002'

var tags = {
  Environment: environment
  Workload: 'cosmosdb-cassandra'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = {
  name: 'cosmos-cassandra-${environment}'
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    capabilities: [
      { name: 'EnableCassandra' }
    ]
    consistencyPolicy: {
      defaultConsistencyLevel: 'BoundedStaleness'
      maxStalenessPrefix: 100000
      maxIntervalInSeconds: 300
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: false
      }
      {
        locationName: 'westus2'
        failoverPriority: 1
        isZoneRedundant: false
      }
    ]
  }
}

resource cassandraKeyspace 'Microsoft.DocumentDB/databaseAccounts/cassandraKeyspaces@2023-04-15' = {
  parent: cosmosAccount
  name: 'ks${environment}'
  properties: {
    resource: {
      id: 'ks${environment}'
    }
    options: {
      throughput: 400
    }
  }
}

output cosmosEndpoint string = cosmosAccount.properties.documentEndpoint
