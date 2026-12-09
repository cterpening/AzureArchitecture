@description('Azure region.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name.')
param workload string = 'cosmos'

@description('Owner tag.')
param owner string = 'app-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Enable the contact outbox by supplying the producer principal object ID.')
@maxLength(36)
param outboxProducerObjectId string = ''

type archiveSettings = {
  producerObjectId: string
  secondaryLocation: string
  startPurge: bool?
}

@description('Enable the archive with a producer principal and a second Azure region. Purging starts disabled.')
param archive archiveSettings?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var accountName = 'cosmos-${workload}-${environment}'
var databaseName = 'db-${workload}'
var objectIdParts = split(outboxProducerObjectId, '-')
var hexDigits = toLower(replace(outboxProducerObjectId, '-', ''))
var invalidDigits = filter(range(0, length(hexDigits)), i => !contains('0123456789abcdef', substring(hexDigits, i, 1)))
var validProducerId = map(objectIdParts, part => length(part)) == [8, 4, 4, 4, 12] && empty(invalidDigits)
var enableOutbox = empty(outboxProducerObjectId)
  ? false
  : (validProducerId ? true : fail('Supply the producer principal object ID as a GUID.'))

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

// When unspecified, the account uses TLS 1.2, the public endpoint, key-based access, and periodic geo-redundant backups every four hours with eight hours of retention. Database throughput, account capacity mode, failover locations and consistency follow the original starter.
module cosmosAccountAvm 'br/public:avm/res/document-db/database-account:0.21.2' = {
  name: 'avm-${uniqueString(deployment().name, accountName, 'cosmosAccount')}'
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
        }
      ],
      place => union({ isZoneRedundant: false }, place)
    )
    defaultConsistencyLevel: 'Session'
    capacityMode: 'Serverless'
    capabilitiesToAdd: []
    sqlDatabases: [
      {
        name: databaseName
      }
    ]
    name: accountName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    databaseAccountOfferType: 'Standard'
    enableTelemetry: enableAvmTelemetry
  }
}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' existing = {
  name: accountName
}

resource database 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-04-15' existing = {
  parent: cosmosAccount
  name: databaseName
}

resource container 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  parent: database
  name: 'items'
  properties: {
    resource: {
      id: 'items'
      partitionKey: {
        paths: ['/id']
        kind: 'Hash'
      }
      defaultTtl: -1
      indexingPolicy: {
        indexingMode: 'consistent'
        includedPaths: [
          {
            path: '/*'
          }
        ]
      }
    }
  }
  dependsOn: [
    cosmosAccountAvm
  ]
}

output cosmosAccountName string = cosmosAccount.name
output cosmosEndpoint string = cosmosAccount.properties.documentEndpoint
output databaseName string = database.name

module outbox '../bicep/./outbox.bicep' = if (enableOutbox) {
  name: 'contact-outbox'
  params: {
    accountName: cosmosAccount.name
    databaseName: database.name
    producerObjectId: outboxProducerObjectId
    location: location
    tags: tags
  }
  dependsOn: [
    cosmosAccountAvm
  ]
}

output outboxWorkerName string = outbox.?outputs.workerName ?? ''

module retention '../bicep/./archive.bicep' = if (archive != null) {
  name: 'cosmos-table-archive'
  params: {
    location: location
    secondaryLocation: archive!.secondaryLocation
    producerObjectId: archive!.producerObjectId
    startPurge: archive!.?startPurge ?? false
    accountName: cosmosAccount.name
    databaseName: database.name
    tags: tags
  }
  dependsOn: [
    cosmosAccountAvm
  ]
}

output archiveFunctionNames object = retention.?outputs.functionNames ?? {}
