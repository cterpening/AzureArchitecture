import { MirrorSettings } from './atlas-mirror.bicep'

@description('Optional Atlas-to-Fabric mirroring job settings.')
param atlasMirror MirrorSettings?

@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'app-team@example.com'
@description('Cost center')
param costCenter string = 'CC-APP-002'

var tags = {
  Environment: environment
  Workload: 'container-apps-jobs'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-aca-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

resource containerAppEnv 'Microsoft.App/managedEnvironments@2023-05-01' = {
  name: 'cae-${environment}'
  location: location
  tags: tags
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: logWorkspace.properties.customerId
        sharedKey: logWorkspace.listKeys().primarySharedKey
      }
    }
  }
}

resource containerAppJob 'Microsoft.App/jobs@2023-05-01' = {
  name: 'job-processor-${environment}'
  location: location
  tags: tags
  properties: {
    environmentId: containerAppEnv.id
    configuration: {
      triggerType: 'Manual'
      replicaTimeout: 600
      replicaRetryLimit: 3
      manualTriggerConfig: {
        parallelism: 1
        replicaCompletionCount: 1
      }
    }
    template: {
      containers: [
        {
          name: 'processor'
          image: 'mcr.microsoft.com/azuredocs/containerapps-helloworld:latest'
          resources: {
            cpu: json('0.5')
            memory: '1Gi'
          }
        }
      ]
    }
  }
}

output jobId string = containerAppJob.id

module mirror './atlas-mirror.bicep' = if (atlasMirror != null) {
  name: 'atlas-mirror-job'
  params: {
    location: location
    environment: environment
    environmentId: containerAppEnv.id
    tags: tags
    settings: atlasMirror!
  }
}
