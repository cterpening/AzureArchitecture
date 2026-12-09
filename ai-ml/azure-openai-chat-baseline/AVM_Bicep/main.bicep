targetScope = 'subscription'

param projectName string
param environment string
param location string = 'eastus'
param tags object = {}
@description('Deploy the billable chat workload in addition to the existing resource group.')
param deployWorkload bool = false
@description('Optional single-tenant Entra API client ID with the Documents.Generate role. Empty disables Word export.')
param documentExportAudience string = ''

@allowed(['S0'])
param openaiSkuName string = 'S0'
param gptModelName string = 'gpt-4o'
param gptModelVersion string = '2024-11-20'
@description('The application calls this alias, independently of the underlying model name.')
param gptDeploymentName string = 'gpt-4o'
@minValue(1)
param gptDeploymentCapacity int = 10
param embeddingModelName string = 'text-embedding-3-large'
param embeddingModelVersion string = '1'
param embeddingDeploymentName string = 'text-embedding-3-large'
@minValue(1)
param embeddingDeploymentCapacity int = 10

@allowed(['basic', 'standard', 'standard2', 'standard3', 'storage_optimized_l1', 'storage_optimized_l2'])
param searchSku string = 'standard'
@minValue(1)
param searchReplicaCount int = 1
@minValue(1)
param searchPartitionCount int = 1
param enableSemanticSearch bool = true
@allowed(['Eventual', 'ConsistentPrefix', 'Session', 'BoundedStaleness', 'Strong'])
param cosmosConsistencyLevel string = 'Session'
@allowed(['LRS', 'GRS', 'RAGRS', 'ZRS', 'GZRS', 'RAGZRS'])
param storageReplicationType string = 'LRS'
param appServiceSku string = 'P1v3'
param enablePrivateEndpoints bool = false
@description('Private mode creates two /26 subnets within this IPv4 range.')
param vnetAddressSpace string = '10.0.0.0/16'
@description('Trusted public IPv4 addresses or CIDRs allowed to reach the app and its SCM site in public mode. Empty denies all ingress.')
param allowedIpAddresses string[] = []
param allowedOrigins string[] = ['*']
param enableContentSafety bool = false
param enableMonitoring bool = true
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceGroupName = 'rg-${projectName}-${environment}'
var commonTags = union(tags, {
  Project: projectName
  Environment: environment
  ManagedBy: 'Bicep'
})

resource rg 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: resourceGroupName
  location: location
  tags: commonTags
}

module workload './workload.bicep' = if (deployWorkload) {
  scope: rg
  name: 'chat-${uniqueString(deployment().name, rg.id)}'
  params: {
    enableAvmTelemetry: enableAvmTelemetry

    location: location
    tags: union(
      {
        Workload: projectName
        Owner: 'platform-team'
        CostCenter: 'Engineering'
        DataClassification: 'Confidential'
      },
      commonTags
    )
    openaiSkuName: openaiSkuName
    documentExportAudience: documentExportAudience
    chatModel: {
      name: gptModelName
      version: gptModelVersion
      alias: gptDeploymentName
      capacity: gptDeploymentCapacity
    }
    embeddingModel: {
      name: embeddingModelName
      version: embeddingModelVersion
      alias: embeddingDeploymentName
      capacity: embeddingDeploymentCapacity
    }
    searchSku: searchSku
    searchReplicaCount: searchReplicaCount
    searchPartitionCount: searchPartitionCount
    enableSemanticSearch: enableSemanticSearch
    cosmosConsistencyLevel: cosmosConsistencyLevel
    storageReplicationType: storageReplicationType
    appServiceSku: appServiceSku
    enablePrivateEndpoints: enablePrivateEndpoints
    vnetAddressSpace: vnetAddressSpace
    allowedIpAddresses: allowedIpAddresses
    allowedOrigins: allowedOrigins
    enableContentSafety: enableContentSafety
    enableMonitoring: enableMonitoring
    logRetentionDays: logRetentionDays
  }
}

output resourceGroupName string = rg.name
output location string = rg.location
output message string = deployWorkload
  ? 'Chat infrastructure provisioned. Release the application and populate its search index.'
  : 'Resource group provisioned. Set deployWorkload to create the chat infrastructure.'
output appHostname string = deployWorkload ? workload!.outputs.appHostname : ''
