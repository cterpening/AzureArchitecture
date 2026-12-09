param amlWorkspaceName string
param location string
param storageAccountId string
param acrId string
param keyVaultId string
param appInsightsId string
param computeClusterVmSize string
param computeClusterVmPriority string
param computeClusterMinNodes int
param computeClusterMaxNodes int
param enableComputeInstance bool
param computeInstanceVmSize string
param tags object

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

module amlWorkspaceAvm 'br/public:avm/res/machine-learning-services/workspace:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, amlWorkspaceName, 'amlWorkspace')}'
  params: {
    associatedStorageAccountResourceId: storageAccountId
    associatedKeyVaultResourceId: keyVaultId
    associatedApplicationInsightsResourceId: appInsightsId
    associatedContainerRegistryResourceId: acrId
    sku: 'Basic'
    publicNetworkAccess: 'Enabled'
    name: amlWorkspaceName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource amlWorkspace 'Microsoft.MachineLearningServices/workspaces@2023-10-01' existing = {
  name: amlWorkspaceName
}

resource computeCluster 'Microsoft.MachineLearningServices/workspaces/computes@2023-10-01' = {
  parent: amlWorkspace
  name: 'cc-${split(amlWorkspaceName, '-')[1]}-${split(amlWorkspaceName, '-')[2]}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    computeType: 'AmlCompute'
    properties: {
      vmSize: computeClusterVmSize
      vmPriority: computeClusterVmPriority
      scaleSettings: {
        minNodeCount: computeClusterMinNodes
        maxNodeCount: computeClusterMaxNodes
        nodeIdleTimeBeforeScaleDown: 'PT15M'
      }
    }
  }
  dependsOn: [
    amlWorkspaceAvm
  ]
}

resource computeInstance 'Microsoft.MachineLearningServices/workspaces/computes@2023-10-01' = if (enableComputeInstance) {
  parent: amlWorkspace
  name: 'ci-${split(amlWorkspaceName, '-')[1]}-${split(amlWorkspaceName, '-')[2]}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    computeType: 'ComputeInstance'
    properties: {
      vmSize: computeInstanceVmSize
    }
  }
  dependsOn: [
    amlWorkspaceAvm
  ]
}

output amlWorkspaceId string = amlWorkspace.id
output amlWorkspaceName string = amlWorkspace.name
output amlWorkspacePrincipalId string = amlWorkspace.identity.principalId
output computeClusterPrincipalId string = computeCluster.identity!.principalId
