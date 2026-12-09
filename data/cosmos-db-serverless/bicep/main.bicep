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

var accountName = 'cosmos-${workload}-${environment}'
var databaseName = 'db-${workload}'
var objectIdParts = split(outboxProducerObjectId, '-')
var hexDigits = toLower(replace(outboxProducerObjectId, '-', ''))
var invalidDigits = filter(range(0, length(hexDigits)), i => !contains('0123456789abcdef', substring(hexDigits, i, 1)))
var validProducerId = map(objectIdParts, part => length(part)) == [8, 4, 4, 4, 12] && empty(invalidDigits)
var enableOutbox = empty(outboxProducerObjectId) ? false : (validProducerId ? true : fail('Supply the producer principal object ID as a GUID.'))

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = {
  name: accountName
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    databaseAccountOfferType: 'Standard'
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
      }
    ]
    capabilities: [
      {
        name: 'EnableServerless'
      }
    ]
  }
}

resource database 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-04-15' = {
  parent: cosmosAccount
  name: databaseName
  properties: {
    resource: {
      id: databaseName
    }
  }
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
}

output cosmosAccountName string = cosmosAccount.name
output cosmosEndpoint string = cosmosAccount.properties.documentEndpoint
output databaseName string = database.name

module outbox './outbox.bicep' = if (enableOutbox) {
  name: 'contact-outbox'
  params: {
    accountName: cosmosAccount.name
    databaseName: database.name
    producerObjectId: outboxProducerObjectId
    location: location
    tags: tags
  }
}

output outboxWorkerName string = outbox.?outputs.workerName ?? ''

module retention './archive.bicep' = if (archive != null) {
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
}

output archiveFunctionNames object = retention.?outputs.functionNames ?? {}
