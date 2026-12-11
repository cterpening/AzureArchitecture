// Azure Machine Learning Batch Inference Pipeline
// AML workspace + compute cluster + ADLS Gen2 + ACR for offline batch scoring

targetScope = 'resourceGroup'

@description('Project name (lowercase alphanumeric, max 10)')
@maxLength(10)
param projectName string

type privateInference = {
  clusterResourceGroup: string
  clusterName: string
  privateFqdn: string
  tlsSecret: string
}
@description('Optional private Azure Machine Learning inference extension on an existing AKS cluster.')
param onlineInference privateInference?

module privateRouter '../bicep/online-inference.bicep' = if (onlineInference != null) {
  scope: resourceGroup(onlineInference!.clusterResourceGroup)
  name: 'private-inference-router'
  params: {
    clusterName: onlineInference!.clusterName
    privateFqdn: onlineInference!.privateFqdn
    certificateName: onlineInference!.tlsSecret
  }
}

@description('Environment name')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Create scoped, identity-based stores for the order forecasting jobs.')
param enableOrderForecast bool = false

@description('Create private datastores for the video scoring job and grant its compute identity scoped access.')
param enableVideoAnalysis bool = false

@description('VM SKU for batch compute cluster')
param computeVmSize string = 'Standard_DS3_v2'

@description('Minimum cluster nodes (0 = scale-to-zero)')
param minNodes int = 0

@description('Maximum cluster nodes')
param maxNodes int = 4

@description('ACR SKU')
@allowed(['Basic', 'Standard', 'Premium'])
param acrSku string = 'Basic'

@description('Log Analytics retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(resourceGroup().id, projectName, environment)
var shortSuffix = substring(suffix, 0, 6)

var amlName = 'aml-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'
var acrName = 'acr${projectName}${shortSuffix}'
var kvName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logName = 'log-${projectName}-${environment}-${shortSuffix}'
var appiName = 'appi-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appiName
  location: location
  tags: commonTags
  kind: 'other'
  properties: {
    Application_Type: 'other'
    WorkspaceResourceId: logWorkspace.id
  }
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-01-01-preview' = {
  name: acrName
  location: location
  tags: commonTags
  sku: {
    name: acrSku
  }
  properties: {
    adminUserEnabled: false
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: kvName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enablePurgeProtection: true
  }
}

module amlWorkspaceAvm 'br/public:avm/res/machine-learning-services/workspace:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, amlName, 'amlWorkspace')}'
  params: {
    associatedStorageAccountResourceId: storage.id
    associatedKeyVaultResourceId: keyVault.id
    associatedApplicationInsightsResourceId: appInsights.id
    associatedContainerRegistryResourceId: acr.id
    sku: 'Basic'
    publicNetworkAccess: 'Enabled'
    name: amlName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    friendlyName: '${projectName} Batch Inference Workspace'
    enableTelemetry: enableAvmTelemetry
  }
}

resource amlWorkspace 'Microsoft.MachineLearningServices/workspaces@2023-04-01' existing = {
  name: amlName
}

// Batch inference compute cluster (scale to zero)
resource batchCluster 'Microsoft.MachineLearningServices/workspaces/computes@2023-04-01' = {
  parent: amlWorkspace
  name: 'cpu-batch-${projectName}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    computeType: 'AmlCompute'
    properties: {
      vmSize: computeVmSize
      vmPriority: 'Dedicated'
      scaleSettings: {
        minNodeCount: minNodes
        maxNodeCount: maxNodes
        nodeIdleTimeBeforeScaleDown: 'PT15M'
      }
    }
  }
  dependsOn: [
    amlWorkspaceAvm
  ]
}

resource amlDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-aml'
  scope: amlWorkspace
  properties: {
    workspaceId: logWorkspace.id
    logs: [
      {
        category: 'AmlComputeClusterEvent'
        enabled: true
      }
      {
        category: 'AmlComputeJobEvent'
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
  dependsOn: [
    amlWorkspaceAvm
  ]
}

module forecastStores '../bicep/./forecast-stores.bicep' = if (enableOrderForecast) {
  name: 'order-forecast-stores'
  params: {
    workspaceName: amlWorkspace.name
    storageName: storage.name
    computePrincipalId: batchCluster.identity.principalId
  }
  dependsOn: [
    amlWorkspaceAvm
  ]
}

module videoStores '../bicep/./forecast-stores.bicep' = if (enableVideoAnalysis) {
  name: 'video-analysis-stores'
  params: {
    sourceName: 'videosource'
    resultsName: 'videoresults'
    workspaceName: amlWorkspace.name
    storageName: storage.name
    computePrincipalId: batchCluster.identity.principalId
  }
  dependsOn: [
    amlWorkspaceAvm
  ]
}

output amlWorkspaceName string = amlWorkspace.name
output batchClusterName string = batchCluster.name
output storageAccountName string = storage.name
output acrLoginServer string = acr.properties.loginServer
