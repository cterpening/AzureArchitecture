@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'db-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DB-002'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'cosmosdb-cassandra'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// When unspecified, the account uses TLS 1.2, the public endpoint, key-based access, and periodic geo-redundant backups every four hours with eight hours of retention. Database throughput, account capacity mode, failover locations and consistency follow the original starter.
module cosmosAccountAvm 'br/public:avm/res/document-db/database-account:0.21.2' = {
  name: 'avm-${uniqueString(deployment().name, 'cosmos-cassandra-${environment}', 'cosmosAccount')}'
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
          locationName: 'westus2'
          failoverPriority: 1
          isZoneRedundant: false
        }
      ],
      place => union({ isZoneRedundant: false }, place)
    )
    defaultConsistencyLevel: 'BoundedStaleness'
    maxStalenessPrefix: 100000
    maxIntervalInSeconds: 300
    capabilitiesToAdd: [
      'EnableCassandra'
    ]
    cassandraKeyspaces: [
      {
        name: 'ks${environment}'
        tags: {}
        throughput: 400
      }
    ]
    name: 'cosmos-cassandra-${environment}'
    location: location
    tags: tags
    databaseAccountOfferType: 'Standard'
    enableTelemetry: enableAvmTelemetry
  }
}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' existing = {
  name: 'cosmos-cassandra-${environment}'
}

output cosmosEndpoint string = cosmosAccount.properties.documentEndpoint
