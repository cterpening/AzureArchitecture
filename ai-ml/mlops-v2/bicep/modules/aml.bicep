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

resource amlWorkspace 'Microsoft.MachineLearningServices/workspaces@2023-10-01' = {
  name: amlWorkspaceName
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    storageAccount: storageAccountId
    containerRegistry: acrId
    keyVault: keyVaultId
    applicationInsights: appInsightsId
  }
  tags: tags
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
}

output amlWorkspaceId string = amlWorkspace.id
output amlWorkspaceName string = amlWorkspace.name
output amlWorkspacePrincipalId string = amlWorkspace.identity.principalId
output computeClusterPrincipalId string = computeCluster.identity!.principalId
