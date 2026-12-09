// =============================================================================
// Azure Container Apps Jobs — Pattern #102
// Scheduled (cron) and event-driven (KEDA queue) Container App Jobs
// =============================================================================

@description('Project name used as a base for resource naming.')
param projectName string

@description('Deployment environment (e.g. dev, staging, prod).')
param environment string

@description('Azure region for all resources.')
param location string = resourceGroup().location

@description('Short suffix appended to resource names for uniqueness.')
param resourceSuffix string

@description('Container image for the jobs.')
param jobImage string = 'mcr.microsoft.com/azure-cli:latest'

@description('Number of vCPUs allocated to each job replica.')
param jobCpu int = 1

@description('Memory allocated to each job replica.')
param jobMemory string = '2Gi'

@description('Maximum number of seconds a job execution may run.')
param jobTimeoutSeconds int = 1800

@description('Number of times to retry a failed job execution.')
param jobRetryLimit int = 2

@description('Cron expression for the scheduled job.')
param cronExpression string = '0 */6 * * *'

@description('Maximum concurrent executions for the event-driven job.')
param eventJobMaxExecutions int = 10

@description('Log Analytics workspace retention in days.')
param logRetentionDays int = 30

@description('Workload owner tag value.')
param owner string

@description('Cost centre tag value.')
param costCenter string

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var baseName = '${projectName}-${environment}-${resourceSuffix}'
var tags = {
  Project: projectName
  Environment: environment
  Owner: owner
  CostCenter: costCenter
  ManagedBy: 'Bicep'
  Pattern: 'container-apps-jobs'
}

var storageAccountName = toLower(replace('st${projectName}${environment}${resourceSuffix}', '-', ''))
var storageBlobDataContributorRoleId = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${baseName}'
  location: location
  tags: tags
  properties: {
    retentionInDays: logRetentionDays
    sku: {
      name: 'PerGB2018'
    }
  }
}

// ---------------------------------------------------------------------------
// Storage Account, Blob Container, and Queue
// ---------------------------------------------------------------------------

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  name: 'default'
  parent: storageAccount
}

resource blobContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: 'job-output'
  parent: blobService
  properties: {
    publicAccess: 'None'
  }
}

resource queueService 'Microsoft.Storage/storageAccounts/queueServices@2023-01-01' = {
  name: 'default'
  parent: storageAccount
}

resource jobQueue 'Microsoft.Storage/storageAccounts/queueServices/queues@2023-01-01' = {
  name: 'job-queue'
  parent: queueService
}

// ---------------------------------------------------------------------------
// Container Apps Environment
// ---------------------------------------------------------------------------

resource containerAppsEnvironment 'Microsoft.App/managedEnvironments@2023-05-01' = {
  name: 'cae-${baseName}'
  location: location
  tags: tags
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: logAnalyticsWorkspace.properties.customerId
        sharedKey: logAnalyticsWorkspace.listKeys().primarySharedKey
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Scheduled Container App Job (cron)
// ---------------------------------------------------------------------------

module scheduledJobAvm 'br/public:avm/res/app/job:0.7.2' = {
  name: 'avm-${uniqueString(deployment().name, 'job-scheduled-${baseName}', 'scheduledJob')}'
  params: {
    environmentResourceId: containerAppsEnvironment.id
    triggerType: 'Schedule'
    replicaTimeout: jobTimeoutSeconds
    replicaRetryLimit: jobRetryLimit
    scheduleTriggerConfig: {
      cronExpression: cronExpression
      parallelism: 1
      replicaCompletionCount: 1
    }
    containers: [
      {
        name: 'scheduled-job'
        image: jobImage
        resources: {
          cpu: string(jobCpu)
          memory: jobMemory
        }
        env: [
          {
            name: 'STORAGE_ACCOUNT_NAME'
            value: storageAccount.name
          }
          {
            name: 'BLOB_CONTAINER_NAME'
            value: blobContainer.name
          }
        ]
      }
    ]
    name: 'job-scheduled-${baseName}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource scheduledJob 'Microsoft.App/jobs@2023-05-01' existing = {
  name: 'job-scheduled-${baseName}'
}

// ---------------------------------------------------------------------------
// Event-Driven Container App Job (KEDA Azure Queue scaler)
// ---------------------------------------------------------------------------

module eventJobAvm 'br/public:avm/res/app/job:0.7.2' = {
  name: 'avm-${uniqueString(deployment().name, 'job-event-${baseName}', 'eventJob')}'
  params: {
    environmentResourceId: containerAppsEnvironment.id
    triggerType: 'Event'
    replicaTimeout: jobTimeoutSeconds
    replicaRetryLimit: jobRetryLimit
    eventTriggerConfig: {
      parallelism: 1
      replicaCompletionCount: 1
      scale: {
        minExecutions: 0
        maxExecutions: eventJobMaxExecutions
        pollingInterval: 30
        rules: [
          {
            name: 'queue-rule'
            type: 'azure-queue'
            metadata: {
              queueName: jobQueue.name
              queueLength: '5'
            }
            auth: [
              {
                secretRef: 'storage-connection'
                triggerParameter: 'connection'
              }
            ]
          }
        ]
      }
    }
    secrets: [
      {
        name: 'storage-connection'
        value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=core.windows.net'
      }
    ]
    containers: [
      {
        name: 'event-job'
        image: jobImage
        resources: {
          cpu: string(jobCpu)
          memory: jobMemory
        }
        env: [
          {
            name: 'STORAGE_ACCOUNT_NAME'
            value: storageAccount.name
          }
          {
            name: 'QUEUE_NAME'
            value: jobQueue.name
          }
        ]
      }
    ]
    name: 'job-event-${baseName}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventJob 'Microsoft.App/jobs@2023-05-01' existing = {
  name: 'job-event-${baseName}'
}

// ---------------------------------------------------------------------------
// RBAC — Storage Blob Data Contributor for both job identities
// ---------------------------------------------------------------------------

resource scheduledJobBlobRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, scheduledJob.id, storageBlobDataContributorRoleId)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      storageBlobDataContributorRoleId
    )
    principalId: scheduledJob.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    scheduledJobAvm
  ]
}

resource eventJobBlobRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, eventJob.id, storageBlobDataContributorRoleId)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      storageBlobDataContributorRoleId
    )
    principalId: eventJob.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    eventJobAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output containerAppsEnvironmentId string = containerAppsEnvironment.id
output scheduledJobName string = scheduledJob.name
output eventJobName string = eventJob.name
output storageAccountName string = storageAccount.name
output jobQueueName string = jobQueue.name
