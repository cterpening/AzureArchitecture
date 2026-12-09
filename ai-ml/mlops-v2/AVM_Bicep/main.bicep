targetScope = 'subscription'

@description('Project name (10 chars max, alphanumeric and hyphens)')
@maxLength(10)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string

@description('Azure region')
param location string = 'eastus2'

@description('Storage replication type')
@allowed(['LRS', 'ZRS', 'GRS', 'RAGRS'])
param storageReplicationType string = 'LRS'

@description('ACR SKU')
@allowed(['Basic', 'Standard', 'Premium'])
param acrSku string = 'Basic'

@description('Compute cluster VM size')
param computeClusterVmSize string = 'Standard_DS3_v2'

@description('Compute cluster VM priority')
@allowed(['Dedicated', 'LowPriority'])
param computeClusterVmPriority string = 'Dedicated'

@description('Minimum compute cluster nodes (0 = scale to zero)')
@minValue(0)
param computeClusterMinNodes int = 0

@description('Maximum compute cluster nodes')
@minValue(1)
param computeClusterMaxNodes int = 4

@description('Enable optional compute instance for interactive development')
param enableComputeInstance bool = false

@description('Compute instance VM size')
param computeInstanceVmSize string = 'Standard_DS3_v2'

@description('Log Analytics retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Additional resource tags')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(subscription().subscriptionId, projectName, environment)
var shortSuffix = substring(suffix, 0, 6)
var resourceGroupName = 'rg-${projectName}-${environment}-${shortSuffix}'
var amlWorkspaceName = 'mlw-${projectName}-${environment}-${shortSuffix}'
var storageAccountName = 'st${replace(projectName, '-', '')}${environment}${shortSuffix}'
var acrName = 'acr${replace(projectName, '-', '')}${environment}${shortSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${shortSuffix}'
var appInsightsName = 'appi-${projectName}-${environment}-${shortSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${shortSuffix}'

var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: 'Platform-Team'
    CostCenter: 'Engineering'
    DataClassification: 'Confidential'
  },
  tags
)

resource rg 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: resourceGroupName
  location: location
  tags: commonTags
}

module storage '../bicep/modules/storage.bicep' = {
  name: 'storage'
  scope: rg
  params: {
    storageAccountName: storageAccountName
    location: location
    replicationType: storageReplicationType
    tags: commonTags
  }
}

module acr '../bicep/modules/acr.bicep' = {
  name: 'acr'
  scope: rg
  params: {
    acrName: acrName
    location: location
    sku: acrSku
    tags: commonTags
  }
}

module keyVault '../bicep/modules/key-vault.bicep' = {
  name: 'keyVault'
  scope: rg
  params: {
    keyVaultName: keyVaultName
    location: location
    tags: commonTags
  }
}

module monitoring '../bicep/modules/monitoring.bicep' = {
  name: 'monitoring'
  scope: rg
  params: {
    logAnalyticsName: logAnalyticsName
    appInsightsName: appInsightsName
    location: location
    logRetentionDays: logRetentionDays
    tags: commonTags
  }
}

module aml 'modules/aml.bicep' = {
  name: 'aml'
  scope: rg
  params: {
    enableAvmTelemetry: enableAvmTelemetry

    amlWorkspaceName: amlWorkspaceName
    location: location
    storageAccountId: storage.outputs.storageAccountId
    acrId: acr.outputs.acrId
    keyVaultId: keyVault.outputs.keyVaultId
    appInsightsId: monitoring.outputs.appInsightsId
    computeClusterVmSize: computeClusterVmSize
    computeClusterVmPriority: computeClusterVmPriority
    computeClusterMinNodes: computeClusterMinNodes
    computeClusterMaxNodes: computeClusterMaxNodes
    enableComputeInstance: enableComputeInstance
    computeInstanceVmSize: computeInstanceVmSize
    tags: commonTags
  }
}

module diagnostics '../bicep/modules/diagnostics.bicep' = {
  name: 'diagnostics'
  scope: rg
  params: {
    projectName: projectName
    environment: environment
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    amlWorkspaceId: aml.outputs.amlWorkspaceId
    keyVaultId: keyVault.outputs.keyVaultId
    storageAccountId: storage.outputs.storageAccountId
    acrId: acr.outputs.acrId
  }
}

output resourceGroupName string = rg.name
output amlWorkspaceName string = aml.outputs.amlWorkspaceName
output amlWorkspaceId string = aml.outputs.amlWorkspaceId
output storageAccountName string = storage.outputs.storageAccountName
output acrName string = acr.outputs.acrName
output keyVaultName string = keyVault.outputs.keyVaultName
output logAnalyticsWorkspaceId string = monitoring.outputs.logAnalyticsWorkspaceId
