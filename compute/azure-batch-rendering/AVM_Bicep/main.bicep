@description('Project name for resource naming (max 10 — Batch account = batch+name+suffix)')
@minLength(2)
@maxLength(10)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Render node VM size')
param renderVmSize string = 'Standard_D4s_v3'

@description('Number of dedicated render nodes')
param renderNodeCount int = 2

@description('Max low-priority (spot) nodes in the spot pool')
param spotPoolMaxNodes int = 10

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var storageName = 'st${projectName}${resourceSuffix}'
var batchAccountName = 'batch${projectName}${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

module batchAccountAvm 'br/public:avm/res/batch/batch-account:0.12.1' = {
  name: 'avm-${uniqueString(deployment().name, batchAccountName, 'batchAccount')}'
  params: {
    storageAccountResourceId: storageAccount.id
    storageAuthenticationMode: 'StorageKeys'
    name: batchAccountName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    poolAllocationMode: 'BatchService'
    enableTelemetry: enableAvmTelemetry
  }
}

resource batchAccount 'Microsoft.Batch/batchAccounts@2023-05-01' existing = {
  name: batchAccountName
}

resource renderPool 'Microsoft.Batch/batchAccounts/pools@2023-05-01' = {
  name: 'render-pool'
  parent: batchAccount
  properties: {
    displayName: 'HPC Rendering Pool'
    vmSize: renderVmSize
    scaleSettings: {
      fixedScale: {
        targetDedicatedNodes: renderNodeCount
        targetLowPriorityNodes: 0
      }
    }
    deploymentConfiguration: {
      virtualMachineConfiguration: {
        imageReference: {
          publisher: 'canonical'
          offer: '0001-com-ubuntu-server-jammy'
          sku: '22_04-lts'
          version: 'latest'
        }
        nodeAgentSkuId: 'batch.node.ubuntu 22.04'
      }
    }
    startTask: {
      commandLine: '/bin/bash -c \'apt-get update && apt-get install -y blender\''
      waitForSuccess: true
      userIdentity: {
        autoUser: {
          elevationLevel: 'Admin'
          scope: 'Pool'
        }
      }
    }
  }
  dependsOn: [
    batchAccountAvm
  ]
}

resource spotPool 'Microsoft.Batch/batchAccounts/pools@2023-05-01' = {
  name: 'render-spot-pool'
  parent: batchAccount
  properties: {
    displayName: 'HPC Rendering Spot Pool'
    vmSize: renderVmSize
    scaleSettings: {
      fixedScale: {
        targetDedicatedNodes: 0
        targetLowPriorityNodes: spotPoolMaxNodes
      }
    }
    deploymentConfiguration: {
      virtualMachineConfiguration: {
        imageReference: {
          publisher: 'canonical'
          offer: '0001-com-ubuntu-server-jammy'
          sku: '22_04-lts'
          version: 'latest'
        }
        nodeAgentSkuId: 'batch.node.ubuntu 22.04'
      }
    }
    startTask: {
      commandLine: '/bin/bash -c \'apt-get update && apt-get install -y blender\''
      waitForSuccess: true
      userIdentity: {
        autoUser: {
          elevationLevel: 'Admin'
          scope: 'Pool'
        }
      }
    }
  }
  dependsOn: [
    batchAccountAvm
  ]
}

resource batchDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-batch-${resourceSuffix}'
  scope: batchAccount
  properties: {
    workspaceId: logAnalytics.id
    logs: [{ category: 'ServiceLog', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
  dependsOn: [
    batchAccountAvm
  ]
}

output batchAccountName string = batchAccount.name
output batchAccountEndpoint string = batchAccount.properties.accountEndpoint
output storageAccountName string = storageAccount.name
output renderPoolName string = renderPool.name
output logAnalyticsWorkspaceId string = logAnalytics.id
