param jobName string
param location string
param streamingUnits int = 1
param eventHubNamespace string
param telemetryEventHubName string
param alertsEventHubName string

@secure()
param streamAnalyticsListenKey string

param storageAccountName string

@secure()
param storageAccountKey string

param telemetryContainerName string

@secure()
param cosmosDbAccountKey string

param cosmosDbAccountId string
param cosmosDbDatabase string
param cosmosDbStateContainer string
param logAnalyticsWorkspaceId string
param tags object = {}

resource job 'Microsoft.StreamAnalytics/streamingjobs@2021-10-01-preview' = {
  name: jobName
  location: location
  properties: {
    sku: {
      name: 'Standard'
    }
    compatibilityLevel: '1.2'
    dataLocale: 'en-US'
    eventsLateArrivalMaxDelayInSeconds: 60
    eventsOutOfOrderMaxDelayInSeconds: 30
    eventsOutOfOrderPolicy: 'Adjust'
    outputErrorPolicy: 'Drop'
    transformation: {
      name: 'query'
      properties: {
        streamingUnits: streamingUnits
        query: '''
SELECT
    IoTHub.ConnectionDeviceId AS deviceId,
    IoTHub.EnqueuedTime AS enqueuedTime,
    *
INTO [output-blob-cold]
FROM [input-iothub] TIMESTAMP BY IoTHub.EnqueuedTime;

SELECT
    IoTHub.ConnectionDeviceId AS deviceId,
    IoTHub.EnqueuedTime AS eventTime,
    temperature,
    \'HIGH_TEMPERATURE\' AS alertType
INTO [output-eventhub-alerts]
FROM [input-iothub] TIMESTAMP BY IoTHub.EnqueuedTime
WHERE temperature > 80;

SELECT
    IoTHub.ConnectionDeviceId AS deviceId,
    IoTHub.EnqueuedTime AS lastSeen,
    temperature,
    humidity,
    pressure
INTO [output-cosmos-state]
FROM [input-iothub] TIMESTAMP BY IoTHub.EnqueuedTime;
'''
      }
    }
    inputs: [
      {
        name: 'input-iothub'
        properties: {
          type: 'Stream'
          datasource: {
            type: 'Microsoft.ServiceBus/EventHub'
            properties: {
              eventHubName: telemetryEventHubName
              serviceBusNamespace: eventHubNamespace
              sharedAccessPolicyName: 'ar-streamanalytics-listen'
              sharedAccessPolicyKey: streamAnalyticsListenKey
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
    ]
    outputs: [
      {
        name: 'output-blob-cold'
        properties: {
          datasource: {
            type: 'Microsoft.Storage/Blob'
            properties: {
              storageAccounts: [
                {
                  accountName: storageAccountName
                  accountKey: storageAccountKey
                }
              ]
              container: telemetryContainerName
              pathPattern: '{date}/{time}/{partition}'
              dateFormat: 'yyyy/MM/dd'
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
      {
        name: 'output-eventhub-alerts'
        properties: {
          datasource: {
            type: 'Microsoft.ServiceBus/EventHub'
            properties: {
              eventHubName: alertsEventHubName
              serviceBusNamespace: eventHubNamespace
              sharedAccessPolicyName: 'RootManageSharedAccessKey'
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
      {
        name: 'output-cosmos-state'
        properties: {
          datasource: {
            type: 'Microsoft.Storage/DocumentDB'
            properties: {
              accountId: cosmosDbAccountId
              accountKey: cosmosDbAccountKey
              database: cosmosDbDatabase
              collectionNamePattern: cosmosDbStateContainer
              partitionKey: 'deviceId'
              documentId: 'deviceId'
            }
          }
        }
      }
    ]
  }
  tags: tags
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${jobName}'
  scope: job
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'Execution'
        enabled: true
      }
      {
        category: 'Authoring'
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

output jobName string = job.name
