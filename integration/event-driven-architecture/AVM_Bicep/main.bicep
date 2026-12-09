@description('Project name used for resource naming')
@minLength(3)
@maxLength(12)
param projectName string = 'eventdriven'

@description('Environment name (dev, staging, prod)')
@allowed([
  'dev'
  'staging'
  'prod'
])
param environment string = 'dev'

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Resource suffix for unique naming')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Storage account replication type')
@allowed([
  'LRS'
  'GRS'
  'RAGRS'
  'ZRS'
  'GZRS'
  'RAGZRS'
])
param storageReplicationType string = 'LRS'

@description('Enable event archival to storage account')
param enableEventArchive bool = true

@description('Service Bus namespace SKU')
@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param serviceBusSku string = 'Standard'

@description('Service Bus Premium capacity (messaging units)')
@allowed([
  1
  2
  4
  8
  16
])
param serviceBusCapacity int = 1

@description('Function App service plan SKU')
@allowed(['FC1'])
param functionPlanSku string = 'FC1'

@description('Subscribe the Event Grid archive endpoint after publishing ArchiveEvent.')
param configureArchiveSubscription bool = false

@description('Deploy Logic Apps workflow')
param enableLogicApps bool = true

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Additional tags to apply to resources')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  Project: projectName
})

var storageAccountName = 'st${projectName}${environment}${resourceSuffix}'
var eventGridTopicName = 'evgt-${projectName}-${environment}-${resourceSuffix}'
var serviceBusNamespaceName = 'sb-${projectName}-${environment}-${resourceSuffix}'
var processorNames = ['eg', 'sb']
var eventGridFunctionName = 'func-flex-eg-${projectName}-${environment}-${resourceSuffix}'
var serviceBusFunctionName = 'func-flex-sb-${projectName}-${environment}-${resourceSuffix}'
var logicAppName = 'logic-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var appInsightsName = 'appi-${projectName}-${environment}-${resourceSuffix}'

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Application Insights
resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  tags: commonTags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// Storage Account
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: storageReplicationType
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

// Blob Services
resource blobServices 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    isVersioningEnabled: true
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}

// Event Archive Container
resource eventArchiveContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = if (enableEventArchive) {
  parent: blobServices
  name: 'event-archive'
  properties: {
    publicAccess: 'None'
  }
}

// Dead-letter Container
resource deadletterContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobServices
  name: 'eventgrid-deadletter'
  properties: {
    publicAccess: 'None'
  }
}

// Event Grid Topic
// The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.
module eventGridTopicAvm 'br/public:avm/res/event-grid/topic:0.10.0' = {
  name: 'avm-${uniqueString(deployment().name, eventGridTopicName, 'eventGridTopic')}'
  params: {
    name: eventGridTopicName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    disableLocalAuth: false
    minimumTlsVersionAllowed: '1.2'
    inputSchema: 'CloudEventSchemaV1_0'
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventGridTopic 'Microsoft.EventGrid/topics@2023-12-15-preview' existing = {
  name: eventGridTopicName
}

// Service Bus Namespace
resource serviceBusNamespace 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' = {
  name: serviceBusNamespaceName
  location: location
  tags: commonTags
  sku: {
    name: serviceBusSku
    capacity: serviceBusSku == 'Premium' ? serviceBusCapacity : null
  }
  properties: {
    minimumTlsVersion: '1.2'
  }
}

// Service Bus Topic - Orders
resource ordersTopicResource 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  parent: serviceBusNamespace
  name: 'orders'
  properties: {
    enablePartitioning: serviceBusSku == 'Standard'
    maxSizeInMegabytes: serviceBusSku == 'Premium' ? 5120 : 1024
    defaultMessageTimeToLive: 'P14D'
    duplicateDetectionHistoryTimeWindow: 'PT10M'
  }
}

// Service Bus Subscription - Order Processor
resource orderProcessorSubscription 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  parent: ordersTopicResource
  name: 'order-processor'
  properties: {
    maxDeliveryCount: 10
    lockDuration: 'PT5M'
    deadLetteringOnMessageExpiration: true
    deadLetteringOnFilterEvaluationExceptions: true
  }
}

// Service Bus Topic - Events
resource eventsTopicResource 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  parent: serviceBusNamespace
  name: 'events'
  properties: {
    enablePartitioning: serviceBusSku == 'Standard'
    maxSizeInMegabytes: serviceBusSku == 'Premium' ? 5120 : 1024
    defaultMessageTimeToLive: 'P14D'
  }
}

// Service Bus Subscription - Event Processor
resource eventProcessorSubscription 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  parent: eventsTopicResource
  name: 'event-processor'
  properties: {
    maxDeliveryCount: 10
    lockDuration: 'PT5M'
    deadLetteringOnMessageExpiration: true
  }
}

// Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enablePurgeProtection: false
  }
}

// Each Flex Consumption plan hosts one app and uses a separate package container.
resource flexPlans 'Microsoft.Web/serverfarms@2024-04-01' = [
  for key in processorNames: {
    name: 'asp-flex-${key}-${projectName}-${environment}-${resourceSuffix}'
    location: location
    tags: commonTags
    sku: {
      name: functionPlanSku
      tier: 'FlexConsumption'
    }
    kind: 'functionapp'
    properties: {
      reserved: true
    }
  }
]

resource releases 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = [
  for key in processorNames: {
    parent: blobServices
    name: 'function-releases-${key}'
    properties: {
      publicAccess: 'None'
    }
  }
]

resource eventGridFunction 'Microsoft.Web/sites@2024-04-01' = {
  name: eventGridFunctionName
  location: location
  tags: commonTags
  kind: 'functionapp,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: flexPlans[0].id
    httpsOnly: true
    functionAppConfig: {
      runtime: {
        name: 'dotnet-isolated'
        version: '11.0'
      }
      deployment: {
        storage: {
          type: 'blobContainer'
          value: '${storageAccount.properties.primaryEndpoints.blob}${releases[0].name}'
          authentication: {
            type: 'SystemAssignedIdentity'
          }
        }
      }
      scaleAndConcurrency: {
        maximumInstanceCount: 100
        instanceMemoryMB: 2048
      }
    }
    siteConfig: {
      appSettings: [
        { name: 'AzureWebJobsStorage__accountName', value: storageAccount.name }
        { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: appInsights.properties.ConnectionString }
        {
          name: 'ServiceBusConnection__fullyQualifiedNamespace'
          value: '${serviceBusNamespace.name}.servicebus.windows.net'
        }
        { name: 'EventGridTopicEndpoint', value: eventGridTopic.properties.endpoint }
        { name: 'ArchiveBlobEndpoint', value: storageAccount.properties.primaryEndpoints.blob }
      ]
    }
  }
  dependsOn: [
    eventGridTopicAvm
  ]
}

resource serviceBusFunction 'Microsoft.Web/sites@2024-04-01' = {
  name: serviceBusFunctionName
  location: location
  tags: commonTags
  kind: 'functionapp,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: flexPlans[1].id
    httpsOnly: true
    functionAppConfig: {
      runtime: {
        name: 'dotnet-isolated'
        version: '11.0'
      }
      deployment: {
        storage: {
          type: 'blobContainer'
          value: '${storageAccount.properties.primaryEndpoints.blob}${releases[1].name}'
          authentication: {
            type: 'SystemAssignedIdentity'
          }
        }
      }
      scaleAndConcurrency: {
        maximumInstanceCount: 100
        instanceMemoryMB: 2048
      }
    }
    siteConfig: {
      appSettings: [
        { name: 'AzureWebJobsStorage__accountName', value: storageAccount.name }
        { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: appInsights.properties.ConnectionString }
        {
          name: 'ServiceBusConnection__fullyQualifiedNamespace'
          value: '${serviceBusNamespace.name}.servicebus.windows.net'
        }
        { name: 'OrderTopic', value: ordersTopicResource.name }
        { name: 'OrderSubscription', value: orderProcessorSubscription.name }
        { name: 'EventTopic', value: eventsTopicResource.name }
        { name: 'EventSubscription', value: eventProcessorSubscription.name }
      ]
    }
  }
}

// Logic App
resource logicApp 'Microsoft.Logic/workflows@2019-05-01' = if (enableLogicApps) {
  name: logicAppName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    state: 'Enabled'
    definition: {
      '$schema': 'https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#'
      contentVersion: '1.0.0.0'
      triggers: {}
      actions: {}
      outputs: {}
    }
  }
}

// Event Grid Subscription - Service Bus
resource eventGridServiceBusSubscription 'Microsoft.EventGrid/eventSubscriptions@2023-12-15-preview' = {
  name: 'servicebus-subscription'
  scope: eventGridTopic
  properties: {
    destination: {
      endpointType: 'ServiceBusTopic'
      properties: {
        resourceId: eventsTopicResource.id
      }
    }
    deadLetterDestination: {
      endpointType: 'StorageBlob'
      properties: {
        resourceId: storageAccount.id
        blobContainerName: deadletterContainer.name
      }
    }
    retryPolicy: {
      maxDeliveryAttempts: 30
      eventTimeToLiveInMinutes: 1440
    }
  }
  dependsOn: [
    eventGridTopicAvm
  ]
}

// RBAC - Event Grid Data Sender
resource eventGridSenderRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(eventGridTopic.id, eventGridFunction.id, 'EventGridDataSender')
  scope: eventGridTopic
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'd5a91429-5739-47e2-a06b-3470a27159e7'
    )
    principalId: eventGridFunction.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    eventGridTopicAvm
  ]
}

// RBAC - Service Bus Data Owner for Event Grid Function
resource serviceBusOwnerEgRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(serviceBusNamespace.id, eventGridFunction.id, 'ServiceBusDataOwner')
  scope: serviceBusNamespace
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '090c5cfd-751d-490a-894a-3ce6f1109419'
    )
    principalId: eventGridFunction.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// RBAC - Service Bus Data Owner for Service Bus Function
resource serviceBusOwnerSbRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(serviceBusNamespace.id, serviceBusFunction.id, 'ServiceBusDataOwner')
  scope: serviceBusNamespace
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '090c5cfd-751d-490a-894a-3ce6f1109419'
    )
    principalId: serviceBusFunction.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Host storage for the Event Grid worker
resource storageBlobContributorRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, eventGridFunction.id, 'StorageBlobDataOwner')
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
    )
    principalId: eventGridFunction.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource serviceBusHostStorage 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, serviceBusFunction.id, 'StorageBlobDataOwner')
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
    )
    principalId: serviceBusFunction.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource archiveSubscription 'Microsoft.EventGrid/eventSubscriptions@2022-06-15' = if (enableEventArchive && configureArchiveSubscription) {
  name: 'archive-subscription'
  scope: eventGridTopic
  properties: {
    eventDeliverySchema: 'CloudEventSchemaV1_0'
    destination: {
      endpointType: 'AzureFunction'
      properties: {
        resourceId: '${eventGridFunction.id}/functions/ArchiveEvent'
        maxEventsPerBatch: 1
        preferredBatchSizeInKilobytes: 64
      }
    }
    deadLetterDestination: {
      endpointType: 'StorageBlob'
      properties: {
        resourceId: storageAccount.id
        blobContainerName: deadletterContainer.name
      }
    }
    retryPolicy: {
      maxDeliveryAttempts: 30
      eventTimeToLiveInMinutes: 1440
    }
  }
  dependsOn: [
    eventGridTopicAvm
  ]
}

// RBAC - Key Vault Secrets User for Event Grid Function
resource keyVaultSecretsEgRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(keyVault.id, eventGridFunction.id, 'KeyVaultSecretsUser')
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4633458b-17de-408a-b874-0445c86b69e6'
    )
    principalId: eventGridFunction.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// RBAC - Key Vault Secrets User for Service Bus Function
resource keyVaultSecretsSbRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(keyVault.id, serviceBusFunction.id, 'KeyVaultSecretsUser')
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4633458b-17de-408a-b874-0445c86b69e6'
    )
    principalId: serviceBusFunction.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// RBAC - Service Bus Data Owner for Logic App
resource serviceBusOwnerLogicRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enableLogicApps) {
  name: guid(serviceBusNamespace.id, logicApp.id, 'ServiceBusDataOwner')
  scope: serviceBusNamespace
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '090c5cfd-751d-490a-894a-3ce6f1109419'
    )
    principalId: logicApp!.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Key Vault Secrets
resource eventGridKeySecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'EventGridKey'
  properties: {
    value: eventGridTopic.listKeys().key1
  }
  dependsOn: [
    keyVaultSecretsEgRole
    keyVaultSecretsSbRole

    eventGridTopicAvm
  ]
}

resource serviceBusConnectionSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'ServiceBusConnectionString'
  properties: {
    value: listKeys(
      '${serviceBusNamespace.id}/AuthorizationRules/RootManageSharedAccessKey',
      serviceBusNamespace.apiVersion
    ).primaryConnectionString
  }
  dependsOn: [
    keyVaultSecretsEgRole
    keyVaultSecretsSbRole
  ]
}

// Outputs
output resourceGroupName string = resourceGroup().name
output eventGridTopicName string = eventGridTopic.name
output eventGridTopicId string = eventGridTopic.id
output eventGridEndpoint string = eventGridTopic.properties.endpoint
output serviceBusNamespaceName string = serviceBusNamespace.name
output serviceBusNamespaceId string = serviceBusNamespace.id
output eventGridFunctionName string = eventGridFunction.name
output serviceBusFunctionName string = serviceBusFunction.name
output logicAppName string = enableLogicApps ? logicApp.name : ''
output storageAccountName string = storageAccount.name
output keyVaultName string = keyVault.name
output keyVaultUri string = keyVault.properties.vaultUri
output applicationInsightsName string = appInsights.name
output logAnalyticsWorkspaceName string = logAnalytics.name
