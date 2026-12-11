targetScope = 'resourceGroup'

@description('Azure region for resources')
param location string = resourceGroup().location

type sensorSettings = {
  resourceGroup: string
  cosmosAccount: string
  postgresServer: string
  workloadPrincipalId: string
}
@description('Databases for the optional Kubernetes sensor pipeline within existing data servers.')
param sensorServices sensorSettings?

module sensorDatabases '../bicep/sensor-services.bicep' = if (sensorServices != null) {
  scope: resourceGroup(sensorServices!.resourceGroup)
  name: 'sensor-databases'
  params: {
    cosmosAccountName: sensorServices!.cosmosAccount
    postgresServerName: sensorServices!.postgresServer
    workloadPrincipalId: sensorServices!.workloadPrincipalId
  }
}

@description('Environment name (dev, staging, prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Number of partitions for Event Hub')
@minValue(2)
@maxValue(32)
param eventHubPartitionCount int = 4

@description('Number of days to retain events in Event Hub')
@minValue(1)
@maxValue(7)
param eventHubRetentionDays int = 7

@description('SKU for Event Hub namespace')
@allowed(['Basic', 'Standard'])
param eventHubSku string = 'Standard'

@description('Throughput units for Event Hub namespace')
@minValue(1)
@maxValue(20)
param eventHubCapacity int = 2

@description('Enable auto-inflate for Event Hub namespace')
param enableEventHubAutoInflate bool = true

@description('Maximum throughput units for auto-inflate')
@minValue(1)
@maxValue(20)
param eventHubMaximumThroughputUnits int = 10

@description('Number of streaming units for Stream Analytics job')
@minValue(1)
@maxValue(192)
param streamingUnits int = 3

@description('Administrator password for SQL Server')
@secure()
param sqlAdminPassword string

@description('SKU for SQL Database')
@allowed(['Basic', 'S0', 'S1', 'S2', 'S3', 'P1', 'P2'])
param sqlDatabaseSku string = 'S1'

@description('Maximum size of SQL Database in GB')
param sqlDatabaseMaxSizeGb int = 10

@description('Enable SQL Database output')
param enableSqlOutput bool = true

@description('Enable Storage output')
param enableStorageOutput bool = true

@description('Enable diagnostics')
param enableDiagnostics bool = true

@description('Number of days to retain logs')
@minValue(0)
@maxValue(365)
param logRetentionDays int = 30

@description('Tags to apply to all resources')
param tags object = {}

// Variables
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(resourceGroup().id, environment)
var eventHubNamespaceName = 'evhns-${environment}-${suffix}'
var eventHubName = 'evh-input-${environment}-${suffix}'
var streamAnalyticsJobName = 'asa-job-${environment}-${suffix}'
var sqlServerName = 'sql-${environment}-${suffix}'
var sqlDatabaseName = 'sqldb-analytics-${environment}-${suffix}'
var storageAccountName = take(replace('st${environment}${suffix}', '-', ''), 24)
var logAnalyticsWorkspaceName = 'log-${environment}-${suffix}'
var sqlAdminLogin = 'sqladmin'

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  Solution: 'Real-time Analytics'
})

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableDiagnostics) {
  name: logAnalyticsWorkspaceName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Event Hub Namespace
// For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
module eventHubNamespaceAvm 'br/public:avm/res/event-hub/namespace:0.15.3' = {
  name: 'avm-${uniqueString(deployment().name, eventHubNamespaceName, 'eventHubNamespace')}'
  params: {
    name: eventHubNamespaceName
    location: location
    tags: commonTags
    skuCapacity: eventHubCapacity
    skuName: eventHubSku
    disableLocalAuth: false
    authorizationRules: []
    publicNetworkAccess: 'Enabled'
    kafkaEnabled: eventHubSku != 'Basic'
    isAutoInflateEnabled: enableEventHubAutoInflate
    maximumThroughputUnits: enableEventHubAutoInflate ? eventHubMaximumThroughputUnits : null
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventHubNamespace 'Microsoft.EventHub/namespaces@2021-11-01' existing = {
  name: eventHubNamespaceName
}

// Event Hub
resource eventHub 'Microsoft.EventHub/namespaces/eventhubs@2021-11-01' = {
  parent: eventHubNamespace
  name: eventHubName
  properties: {
    partitionCount: eventHubPartitionCount
    messageRetentionInDays: eventHubRetentionDays
  }
  dependsOn: [
    eventHubNamespaceAvm
  ]
}

// Event Hub Consumer Group
resource consumerGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2021-11-01' = {
  parent: eventHub
  name: 'stream-analytics-consumer'
}

// Event Hub Authorization Rules
resource streamAnalyticsAuthRule 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2021-11-01' = {
  parent: eventHub
  name: 'stream-analytics-listen'
  properties: {
    rights: ['Listen']
  }
}

resource producerAuthRule 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2021-11-01' = {
  parent: eventHub
  name: 'producer-send'
  properties: {
    rights: ['Send']
  }
}

// Storage Account
resource storageAccount 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

// Storage Containers
resource rawContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${storageAccount.name}/default/raw-events'
  properties: {
    publicAccess: 'None'
  }
}

resource processedContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = if (enableStorageOutput) {
  name: '${storageAccount.name}/default/processed-events'
  properties: {
    publicAccess: 'None'
  }
}

resource archivedContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${storageAccount.name}/default/archived-events'
  properties: {
    publicAccess: 'None'
  }
}

// SQL Server
resource sqlServer 'Microsoft.Sql/servers@2022-05-01-preview' = if (enableSqlOutput) {
  name: sqlServerName
  location: location
  tags: commonTags
  properties: {
    administratorLogin: sqlAdminLogin
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
  }
}

// SQL Database
resource sqlDatabase 'Microsoft.Sql/servers/databases@2022-05-01-preview' = if (enableSqlOutput) {
  parent: sqlServer
  name: sqlDatabaseName
  location: location
  tags: commonTags
  sku: {
    name: sqlDatabaseSku
    tier: contains(sqlDatabaseSku, 'S') ? 'Standard' : (contains(sqlDatabaseSku, 'P') ? 'Premium' : 'Basic')
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: sqlDatabaseMaxSizeGb * 1024 * 1024 * 1024
  }
}

// SQL Firewall Rule - Allow Azure Services
resource sqlFirewallRule 'Microsoft.Sql/servers/firewallRules@2022-05-01-preview' = if (enableSqlOutput) {
  parent: sqlServer
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// Stream Analytics Job
resource streamAnalyticsJob 'Microsoft.StreamAnalytics/streamingjobs@2021-10-01-preview' = {
  name: streamAnalyticsJobName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    sku: {
      name: 'Standard'
    }
    outputErrorPolicy: 'Drop'
    eventsOutOfOrderPolicy: 'Adjust'
    eventsOutOfOrderMaxDelayInSeconds: 5
    eventsLateArrivalMaxDelayInSeconds: 60
    dataLocale: 'en-US'
    compatibilityLevel: '1.2'
    transformation: {
      name: 'Transformation'
      properties: {
        streamingUnits: streamingUnits
        query: '''
          -- Input from Event Hub
          WITH FilteredEvents AS (
              SELECT
                  EventId,
                  EventType,
                  DeviceId,
                  Value,
                  CAST(Timestamp AS datetime) AS EventTime,
                  Location
              FROM
                  [input-eventhub] TIMESTAMP BY Timestamp
              WHERE
                  EventType IS NOT NULL
                  AND Value IS NOT NULL
                  AND DeviceId IS NOT NULL
          )
          
          -- Aggregate with tumbling window (5 minutes)
          SELECT
              EventType,
              COUNT(*) AS EventCount,
              AVG(Value) AS AvgValue,
              MIN(Value) AS MinValue,
              MAX(Value) AS MaxValue,
              System.Timestamp() AS WindowEnd
          INTO
              [output-sql]
          FROM
              FilteredEvents
          GROUP BY
              EventType,
              TumblingWindow(minute, 5)
          
          -- Raw events to storage
          SELECT
              *
          INTO
              [output-storage]
          FROM
              FilteredEvents
        '''
      }
    }
  }
}

// Stream Analytics Input
resource streamAnalyticsInput 'Microsoft.StreamAnalytics/streamingjobs/inputs@2021-10-01-preview' = {
  parent: streamAnalyticsJob
  name: 'input-eventhub'
  properties: {
    type: 'Stream'
    datasource: {
      type: 'Microsoft.ServiceBus/EventHub'
      properties: {
        serviceBusNamespace: eventHubNamespaceName
        eventHubName: eventHubName
        consumerGroupName: 'stream-analytics-consumer'
        authenticationMode: 'ConnectionString'
        sharedAccessPolicyName: 'stream-analytics-listen'
        sharedAccessPolicyKey: streamAnalyticsAuthRule.listKeys().primaryKey
      }
    }
    serialization: {
      type: 'Json'
      properties: {
        encoding: 'UTF8'
      }
    }
  }
}

// Stream Analytics Output - SQL
resource streamAnalyticsOutputSql 'Microsoft.StreamAnalytics/streamingjobs/outputs@2021-10-01-preview' = if (enableSqlOutput) {
  parent: streamAnalyticsJob
  name: 'output-sql'
  properties: {
    datasource: {
      type: 'Microsoft.Sql/Server/Database'
      properties: {
        server: sqlServerName
        database: sqlDatabaseName
        user: sqlAdminLogin
        password: sqlAdminPassword
        table: 'AggregatedEvents'
      }
    }
  }
}

// Stream Analytics Output - Storage
resource streamAnalyticsOutputStorage 'Microsoft.StreamAnalytics/streamingjobs/outputs@2021-10-01-preview' = if (enableStorageOutput) {
  parent: streamAnalyticsJob
  name: 'output-storage'
  properties: {
    datasource: {
      type: 'Microsoft.Storage/Blob'
      properties: {
        storageAccounts: [
          {
            accountName: storageAccountName
            accountKey: storageAccount.listKeys().keys[0].value
          }
        ]
        container: 'processed-events'
        pathPattern: 'events/{date}/{time}'
        dateFormat: 'yyyy-MM-dd'
        timeFormat: 'HH'
      }
    }
    serialization: {
      type: 'Json'
      properties: {
        encoding: 'UTF8'
        format: 'LineSeparated'
      }
    }
  }
}

// Outputs
output eventHubNamespaceName string = eventHubNamespace.name
output eventHubName string = eventHub.name
output streamAnalyticsJobName string = streamAnalyticsJob.name
output sqlServerName string = enableSqlOutput ? sqlServer.name : ''
output sqlServerFqdn string = enableSqlOutput ? sqlServer.properties.fullyQualifiedDomainName : ''
output sqlDatabaseName string = enableSqlOutput ? sqlDatabase.name : ''
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = enableDiagnostics ? logAnalytics.id : ''
